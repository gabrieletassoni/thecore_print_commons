# frozen_string_literal: true

require 'test_helper'

class PrintSingleBarcodeAuthorizationTest < ActiveJob::TestCase
  include PrintFixtures

  setup do
    @user = signed_in_user
  end

  test 'PRN-001 a signed-in user may print' do
    printer = printer_with

    assert_equal 200, call(printer, { 'description' => 'Bolt' }).last
    assert_enqueued_with(job: PrintJob, args: ['192.0.2.10', 9100, '^XA^FDBolt^FS^XZ'])
  end

  test 'PRN-001 without a user in current_user_id the action is refused and nothing prints' do
    printer = printer_with

    [nil, 0].each do |user_id|
      assert_raises(CanCan::AccessDenied) { call(printer, { 'description' => 'Bolt' }, user_id: user_id) }
    end
    assert_no_enqueued_jobs
  end

  test "PRN-001 a user the host's Ability refuses cannot print" do
    printer = printer_with
    refusing = Class.new(::Ability) do
      def initialize(user)
        super
        cannot :print_single_barcode, Printer
      end
    end

    with_ability(refusing) do
      error = assert_raises(CanCan::AccessDenied) { call(printer, { 'description' => 'Bolt' }) }
      assert_equal :print_single_barcode, error.action
      assert_equal printer, error.subject
    end
    assert_no_enqueued_jobs
  end

  private

  def with_ability(klass)
    original = ::Ability
    Object.send(:remove_const, :Ability)
    Object.const_set(:Ability, klass)
    yield
  ensure
    Object.send(:remove_const, :Ability)
    Object.const_set(:Ability, original)
  end
end
