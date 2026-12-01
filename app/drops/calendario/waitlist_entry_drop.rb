class Calendario::WaitlistEntryDrop < BaseDrop
  def service_name
    @obj.service.name
  end

  # En blanco si la entrada es por especialidad -- la plantilla usa
  # {% if %} para mostrar uno u otro (ver "professional_or_specialty_name"
  # abajo si un mensaje simple sin condicional es suficiente).
  def professional_name
    @obj.professional&.name.to_s
  end

  def specialty_name
    @obj.specialty&.name.to_s
  end

  # Un solo campo con el que sea que haya quedado registrado -- pensado para
  # plantillas simples de una sola linea que no necesitan distinguir los dos
  # casos (la mayoria). Las plantillas que si quieran distinguir usan los
  # dos campos de arriba directo.
  def professional_or_specialty_name
    @obj.professional&.name || @obj.specialty&.name.to_s
  end
end
