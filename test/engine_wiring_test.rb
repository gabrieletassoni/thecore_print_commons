# frozen_string_literal: true

require 'test_helper'

class EngineWiringTest < ActiveSupport::TestCase
  GEM_ROOT = File.expand_path('..', __dir__)

  test 'PRN-025 the schema keeps the legacy printer columns, untranslated' do
    assert_equal %w[id name description ip template qty translation created_at updated_at temperature
                    print_template_id default port], Printer.column_names
    assert_equal %w[id name description template translation_matrix created_at updated_at], PrintTemplate.column_names
    assert_equal 9100, Printer.columns_hash['port'].default.to_i
    assert_equal 'false', Printer.columns_hash['default'].default
    assert_empty ActiveRecord::Base.connection.foreign_keys(:printers)
    assert_includes Rails.application.config.paths['db/migrate'].to_a, File.join(GEM_ROOT, 'db/migrate')

    %i[en it].each do |locale|
      %w[template qty translation].each do |column|
        assert_not I18n.exists?("activerecord.attributes.printer.#{column}", locale), "#{locale}: printer.#{column}"
      end
    end
  end

  test 'PRN-027 no routes, no boot hook, no seed' do
    %w[config/routes.rb db/seeds.rb lib/tasks config/initializers/after_initialize_for_thecore_print_commons.rb
       config/initializers/thecore_print_commons_static_links.rb app/assets].each do |path|
      assert_not File.exist?(File.join(GEM_ROOT, path)), "#{path} should be gone"
    end
    assert_empty Rails.application.routes.routes.map { |r| r.path.spec.to_s }.grep(/print/)
    assert_empty ThecorePrintCommons::Engine.paths['db/seeds.rb'].existent
    assert_output('') { ThecorePrintCommons::Engine.load_seed }
  end

  test 'PRN-028 translations' do
    I18n.with_locale(:en) do
      assert_equal 'Active', Printer.human_attribute_name(:default)
      assert_equal %w[Printer Printers], [Printer.model_name.human, Printer.model_name.human(count: 2)]
      assert_equal ['Print Template', 'Print Templates'],
                   [PrintTemplate.model_name.human, PrintTemplate.model_name.human(count: 2)]
      assert_match(/one placeholder name per line/i, I18n.t('admin.help.print_template.translation_matrix'))
      assert_equal 'is not an IP address or a host name',
                   I18n.t('activerecord.errors.models.printer.attributes.ip.not_an_address')
    end
    I18n.with_locale(:it) do
      assert_equal 'Attiva', Printer.human_attribute_name(:default)
      assert_equal %w[Stampante Stampanti], [Printer.model_name.human, Printer.model_name.human(count: 2)]
      assert_equal ['Modello di Stampa', 'Modelli di Stampa'],
                   [PrintTemplate.model_name.human, PrintTemplate.model_name.human(count: 2)]
      assert_match(/un nome di segnaposto per riga/i, I18n.t('admin.help.print_template.translation_matrix'))
      assert_equal 'non è un indirizzo IP né un nome host',
                   I18n.t('activerecord.errors.models.printer.attributes.ip.not_an_address')
    end
    %i[en it].each do |locale|
      assert_not I18n.exists?('activerecord.models.print_job', locale)
      assert_not I18n.exists?('activerecord.attributes.print_job', locale)
    end
  end
end
