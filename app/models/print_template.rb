class PrintTemplate < ApplicationRecord
  include Api::PrintTemplate
  include RailsAdmin::PrintTemplate
  
  # Printers a refused destroy names before "and N more" (PRN-016).
  NAMED_PRINTERS = 5

  # A template in use cannot be destroyed (PRN-016): the guard first, with a message naming the
  # printers (#16); restrict_with_error stays behind it.
  before_destroy :refuse_while_used, prepend: true
  has_many :printers, inverse_of: :print_template, dependent: :restrict_with_error

  validates :name, presence: true
  validates :template, presence: true

  private

  def refuse_while_used
    count = printers.count
    return if count.zero?

    names = printers.order(:name).limit(NAMED_PRINTERS).pluck(:name).join(', ')
    names += I18n.t('thecore_print_commons.more_printers', count: count - NAMED_PRINTERS) if count > NAMED_PRINTERS
    errors.add(:base, :in_use_by_printers, count: count, names: names)
    throw :abort
  end
end
