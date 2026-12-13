class PrintTemplate < ApplicationRecord
  include Api::PrintTemplate
  include RailsAdmin::PrintTemplate
  
  # A template in use cannot be destroyed (PRN-016).
  has_many :printers, inverse_of: :print_template, dependent: :restrict_with_error

  validates :name, presence: true
  validates :template, presence: true
end
