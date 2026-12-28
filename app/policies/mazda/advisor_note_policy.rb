# Quién puede leer y escribir notas de seguimiento.
#
# Leer y escribir se separan a propósito: alguien puede tener derecho a ver
# las notas de su equipo sin tenerlo a escribir evaluaciones sobre personas.
# Hoy escribir es de administradores; leer alcanza a cualquiera que ya pueda
# ver el informe, recortado por su report_filter_scope (ver
# MazdaAdvisorNote.visible_to).
class Mazda::AdvisorNotePolicy < ApplicationPolicy
  def index?
    reader?
  end

  def show?
    reader? && visible?
  end

  def create?
    writer?
  end

  def update?
    writer? && visible?
  end

  alias review? update?

  def destroy?
    # Solo quien la escribió o un administrador: una nota es la versión de
    # alguien sobre otra persona, no un dato compartido que cualquiera pueda
    # borrar.
    @account_user.administrator? || record.author_id == @user.id
  end

  private

  def reader?
    Mazda::ReportPolicy.new(user_context, account).show?
  end

  def writer?
    @account_user.administrator?
  end

  def visible?
    return true unless record.is_a?(MazdaAdvisorNote)

    MazdaAdvisorNote.visible_to(@account_user).exists?(id: record.id)
  end

  class Scope < ApplicationPolicy::Scope
    # Devuelve vacío si el usuario no alcanza el informe, en vez de confiar
    # en que el controlador haya autorizado antes. Un policy_scope suelto en
    # un endpoint futuro filtraría todas las notas de la cuenta.
    def resolve
      return scope.none unless Mazda::ReportPolicy.new(user_context, account).show?

      scope.visible_to(account_user)
    end
  end
end
