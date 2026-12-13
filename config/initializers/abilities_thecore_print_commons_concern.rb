module Abilities
  # Merged into the host's Ability by thecore_auth_commons. Every signed-in user may print on any
  # printer (PRN-026), so the frontends and zpl_management's print_with_status keep working now
  # that print_single_barcode authorizes its caller (PRN-001); a host restricts it with
  # `cannot :print_single_barcode, Printer` (a role permission or its own ability).
  class ThecorePrintCommon
    include CanCan::Ability

    def initialize(user)
      return if user.blank?

      can :print_single_barcode, Printer
    end
  end
end
