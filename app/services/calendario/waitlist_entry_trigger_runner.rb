# Equivalente de Calendario::AppointmentTriggerRunner pero para
# Calendario::WaitlistEntry -- un unico evento posible (crear la entrada),
# asi que no necesita la maquinaria de reservas/occurrence_token de
# AppointmentTriggerFiring (eso existe para proteger contra reintentos y
# reagendados/cambios de estado repetidos, que no aplican aqui: una entrada
# de lista de espera se crea una sola vez).
#
# Mismas garantias que el runner de citas: nunca bloquea la creacion de la
# entrada si falla (el caller, WaitlistEntry#send_confirmation_message, ya
# tiene su propio rescue), test_mode deja nota privada en vez de mandar de
# verdad, y un fallo real deja nota privada pidiendo seguimiento manual.
class Calendario::WaitlistEntryTriggerRunner
  pattr_initialize [:trigger!, :waitlist_entry!]

  def perform
    return unless trigger.active?
    return unless trigger.applies_to_waitlist_entry?(waitlist_entry)
    return if contact.phone_number.blank?

    trigger.test_mode? ? create_private_note.present? : send_template_message
  end

  private

  delegate :inbox, to: :trigger
  delegate :account, to: :waitlist_entry
  delegate :contact, to: :waitlist_entry

  def drop
    @drop ||= Calendario::WaitlistEntryDrop.new(waitlist_entry)
  end

  def resolve_content_variables
    mapping = trigger.template_params['variable_mapping'] || {}
    mapping.transform_values { |expression| render_liquid_expression(expression) }
  end

  def render_liquid_expression(expression)
    Liquid::Template.parse("{{ #{expression} }}").render!(
      'contact' => ContactDrop.new(contact), 'waitlist_entry' => drop, 'account' => AccountDrop.new(account)
    )
  rescue Liquid::Error
    ''
  end

  def find_or_create_conversation
    contact_inbox = contact.contact_inboxes.find_by(inbox_id: inbox.id) || ContactInboxBuilder.new(
      contact: contact, inbox: inbox
    ).perform
    return if contact_inbox.blank?

    existing = if inbox.lock_to_single_conversation
                 contact_inbox.conversations.last
               else
                 contact_inbox.conversations.where.not(status: :resolved).last
               end

    existing || Conversation.create!(account: account, inbox: inbox, contact: contact, contact_inbox: contact_inbox)
  end

  def preview_text
    "#{trigger.template_params['friendly_name'].presence || 'Confirmación de lista de espera'} -- " \
      "#{contact.name}: #{drop.service_name}, #{drop.professional_name.presence || drop.specialty_name}."
  end

  def create_private_note
    conversation = find_or_create_conversation
    return if conversation.blank?

    conversation.messages.create!(
      account: account, inbox: inbox, sender: Current.user, private: true, message_type: :outgoing,
      content: "[PRUEBA -- este disparador esta en modo de prueba, nunca se envio un mensaje real]\n\n#{preview_text}"
    )
  rescue StandardError => e
    ChatwootExceptionTracker.new(e, account: account).capture_exception
  end

  def send_template_message
    conversation = find_or_create_conversation
    return false if conversation.blank?

    message = conversation.messages.build(
      account: account, inbox: inbox, message_type: :outgoing,
      content: preview_text, content_attributes: { skip_send_reply: true }
    )
    result = Twilio::SendOnTwilioService.new(message: message).send_csat_template_message(
      phone_number: conversation.contact_inbox.source_id, content_sid: trigger.template_params['content_sid'],
      content_variables: resolve_content_variables
    )
    apply_send_result(message, result)
  end

  def apply_send_result(message, result)
    success = result[:success].present?
    message.source_id = result[:message_id] if success && result[:message_id].present?
    message.status = :failed unless success
    message.save!
    warn_send_failed(message.conversation, result) unless success
    success
  end

  def warn_send_failed(conversation, result)
    return if conversation.blank?

    detail = [result[:code] ? "código #{result[:code]}" : nil, result[:error]].compact.join(': ')
    conversation.messages.create!(
      account: account, inbox: inbox, sender: Current.user, private: true, message_type: :outgoing,
      content: '⚠️ No se pudo enviar la confirmación de lista de espera por WhatsApp ' \
               "(#{detail.presence || 'puede que el número no tenga WhatsApp'})."
    )
  rescue StandardError => e
    ChatwootExceptionTracker.new(e, account: account).capture_exception
  end
end
