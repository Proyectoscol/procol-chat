# Envia (o deja nota de prueba) la confirmacion de "quedaste en lista de
# espera" -- checklist: "Enviar confirmacion al ingresar a la lista. Indicar
# por WhatsApp el servicio solicitado y el profesional o la especialidad que
# quedo registrada." Un solo registro de configuracion por cuenta (ver
# Calendario::WaitlistConfirmationSetting), no una lista de disparadores
# como Calendario::AppointmentEventTrigger -- aqui solo hay UN evento posible
# (crear la entrada).
#
# Mismo patron que Calendario::AppointmentTriggerRunner: nunca bloquea la
# creacion de la entrada si falla (se llama desde un after_create, con
# rescue en el caller), test_mode deja nota privada en vez de mandar de
# verdad, y un fallo real deja nota privada pidiendo seguimiento manual.
class Calendario::WaitlistConfirmationSender
  pattr_initialize [:waitlist_entry!]

  def perform
    return unless setting&.active? && setting.content_sid.present?
    return if contact.phone_number.blank?

    setting.test_mode? ? create_private_note : send_real_message
  end

  private

  delegate :account, to: :waitlist_entry
  delegate :contact, to: :waitlist_entry

  def setting
    @setting ||= account.calendario_waitlist_confirmation_setting
  end

  def inbox
    setting.inbox
  end

  def drop
    @drop ||= Calendario::WaitlistEntryDrop.new(waitlist_entry)
  end

  def resolve_content_variables
    setting.variable_mapping.transform_values { |expression| render_liquid_expression(expression) }
  end

  def render_liquid_expression(expression)
    Liquid::Template.parse("{{ #{expression} }}").render!(
      'contact' => ContactDrop.new(contact), 'waitlist_entry' => drop, 'account' => AccountDrop.new(account)
    )
  rescue Liquid::Error
    ''
  end

  def find_or_create_conversation
    contact_inbox = contact.contact_inboxes.find_by(inbox_id: inbox.id) ||
                    ContactInboxBuilder.new(contact: contact, inbox: inbox).perform
    return if contact_inbox.blank?

    existing = if inbox.lock_to_single_conversation
                 contact_inbox.conversations.last
               else
                 contact_inbox.conversations.where.not(status: :resolved).last
               end

    existing || Conversation.create!(account: account, inbox: inbox, contact: contact, contact_inbox: contact_inbox)
  end

  def preview_text
    "Confirmacion de lista de espera para #{contact.name}: servicio #{drop.service_name}, " \
      "#{drop.professional_name.presence || drop.specialty_name}."
  end

  def create_private_note
    conversation = find_or_create_conversation
    return if conversation.blank?

    conversation.messages.create!(
      account: account, inbox: inbox, sender: Current.user, private: true, message_type: :outgoing,
      content: "[PRUEBA -- confirmacion de lista de espera en modo de prueba, nunca se envio un mensaje real]\n\n#{preview_text}"
    )
  rescue StandardError => e
    ChatwootExceptionTracker.new(e, account: account).capture_exception
  end

  def send_real_message
    conversation = find_or_create_conversation
    return if conversation.blank?

    message = conversation.messages.build(
      account: account, inbox: inbox, message_type: :outgoing,
      content: setting.friendly_name.presence || preview_text, content_attributes: { skip_send_reply: true }
    )
    result = Twilio::SendOnTwilioService.new(message: message).send_csat_template_message(
      phone_number: conversation.contact_inbox.source_id, content_sid: setting.content_sid,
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
