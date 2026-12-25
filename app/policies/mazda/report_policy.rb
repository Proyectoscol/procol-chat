# Autoriza el informe Mazda Completitud.
#
# Antes el controlador usaba `check_admin_authorization?`, que exige
# `account_user.administrator?` — el enum de account_users.role, independiente
# del rol custom. Como los roles custom REEMPLAZAN los permisos base (ver
# Enterprise::AccountUser#permissions), un usuario con rol custom nunca es
# administrator?, así que gatear solo las rutas de Vue habría dejado que la
# página cargara y que cada petición devolviera 403.
#
# Mismo patrón que Enterprise::ContactPolicy con lead_stats_manage: admin
# completo, o el permiso concreto.
class Mazda::ReportPolicy < ApplicationPolicy
  PERMISSION = 'mazda_completitud_manage'.freeze

  def show?
    authorized?
  end

  def drilldown?
    authorized?
  end

  private

  def authorized?
    @account_user.administrator? || permitted_by_custom_role?
  end

  def permitted_by_custom_role?
    @account_user.custom_role&.permissions&.include?(PERMISSION) || false
  end
end
