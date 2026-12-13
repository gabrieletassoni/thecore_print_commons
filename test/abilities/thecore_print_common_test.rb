# frozen_string_literal: true

require 'test_helper'

# Not inside Abilities: thecore_auth_commons merges every class of that module into Ability.
class ThecorePrintCommonAbilityTest < ActiveSupport::TestCase
  include PrintFixtures

  test 'PRN-026 every signed-in user may print on any printer, nobody else' do
    printer = printer_with
    ability = Abilities::ThecorePrintCommon.new(signed_in_user)

    assert ability.can?(:print_single_barcode, printer)
    assert ability.can?(:print_single_barcode, Printer)
    assert_equal 1, ability.send(:rules).size
    assert_not Abilities::ThecorePrintCommon.new(nil).can?(:print_single_barcode, printer)
    assert_empty Abilities::ThecorePrintCommon.new(nil).send(:rules)
  end

  test "PRN-026 the host's Ability carries the right, and a host cannot takes it away" do
    printer = printer_with
    user = signed_in_user

    assert ::Ability.new(user).can?(:print_single_barcode, printer)

    ability = ::Ability.new(user)
    ability.cannot :print_single_barcode, Printer
    assert_not ability.can?(:print_single_barcode, printer)
  end
end
