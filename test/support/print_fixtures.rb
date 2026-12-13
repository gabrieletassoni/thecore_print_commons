# Records the tests build: a print template, a printer using it and a signed-in user (the
# endpoint authorizes the user in params[:current_user_id], PRN-001).
module PrintFixtures
  PASSWORD = "Sup3r-Secret-Pass!".freeze

  def template_with(template: "^XA^FD$description^FS^XZ", translation_matrix: "description")
    PrintTemplate.create!(name: "Label", template: template, translation_matrix: translation_matrix)
  end

  def printer_with(template: "^XA^FD$description^FS^XZ", translation_matrix: "description", ip: "192.0.2.10", port: 9100)
    Printer.create!(name: "Zebra", ip: ip, port: port,
                    print_template: template_with(template: template, translation_matrix: translation_matrix))
  end

  def signed_in_user(admin: false)
    User.create!(email: "user-#{SecureRandom.hex(4)}@example.com", password: PASSWORD,
                 password_confirmation: PASSWORD, admin: admin)
  end
end
