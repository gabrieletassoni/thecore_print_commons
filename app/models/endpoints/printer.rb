class Endpoints::Printer < NonCrudEndpoints
  ERROR_SCHEMA = {
    content: {
      "application/json": { schema: { type: "object", properties: { error: { type: "string" } } } }
    }
  }.freeze

  self.desc "Printer", :print_single_barcode, {
    post: {
      summary: "Print a single barcode",
      description: "Fills the printer's print template and sends it to the printer in the background. " \
                   "Each non-blank line of the template's translation matrix names a $placeholder, " \
                   "replaced by the request parameter of that name (^ and ~ removed). " \
                   "Needs can :print_single_barcode on the printer (every signed-in user by default).",
      operationId: "print_single_barcode",
      tags: ["Printer"],
      requestBody: {
        required: true,
        content: {
          "application/json": {
            schema: {
              type: "object",
              properties: {
                id: { type: "integer" },
                quantity: { type: "integer" },
                description: { type: "string" },
                location: { type: "string" },
                serial: { type: "string" }
              }
            }
          }
        }
      },
      responses: {
        200 => {
          description: "The print job was enqueued (not a proof that the printer printed)",
          content: {
            "application/json": { schema: { type: "object", properties: { info: { type: "string" } } } }
          }
        },
        403 => ERROR_SCHEMA.merge(description: "The user may not print on this printer"),
        404 => ERROR_SCHEMA.merge(description: "No printer with this id"),
        422 => ERROR_SCHEMA.merge(description: "The printer has no print template")
      }
    }
  }

  # Request parameters model_driven_api adds to every custom action: never printed (PRN-005), so a
  # matrix line "token" can't put the caller's bearer token on a label.
  REQUEST_METADATA = %w[token request_url remote_ip request_verb request_id].freeze
  # The ZPL command prefixes: removed from values, so a value can't close the label and send
  # commands of its own (PRN-005).
  ZPL_COMMAND_PREFIXES = /[\^~]/

  def print_single_barcode(params)
    printer = Printer.find(params[:id])
    authorize_caller!(params, printer)
    template = printer.print_template
    return { error: "printer has no print template" }, 422 if template.nil?

    text = fill(template.template, template.translation_matrix, params)
    ::PrintJob.perform_later(printer.ip, printer.port, text)
    return { info: "Print job sent in background to #{printer.ip} on port #{printer.port}" }, 200
  rescue ActiveRecord::RecordNotFound => e
    return { error: e.message }, 404
  end

  private

  # Each non-blank line of the translation matrix names a placeholder "$<name>" in the template,
  # replaced by the request's parameter of the same name (empty when missing). One pass, longest
  # names first (PRN-004): a value is never read again, and "$desc" never eats "$description".
  def fill(template, translation_matrix, params)
    names = translation_matrix.to_s.lines.map(&:strip).reject(&:blank?).uniq
    return template.dup if names.empty?

    pattern = Regexp.union(names.sort_by { |name| -name.length }.map { |name| "$#{name}" })
    # Block form: backslashes in a value stay literal.
    template.gsub(pattern) { |placeholder| value_for(params, placeholder.delete_prefix("$")) }
  end

  def value_for(params, name)
    return "" if REQUEST_METADATA.include?(name)

    params[name].to_s.gsub(ZPL_COMMAND_PREFIXES, "")
  end

  # model_driven_api checks no ability for custom actions unless its authorize_custom_actions
  # setting is on, so the action authorizes its caller itself (PRN-001): the user model_driven_api
  # put in params[:current_user_id], against the host's Ability. CanCan::AccessDenied is a 403.
  def authorize_caller!(params, printer)
    user = ::User.find_by(id: params[:current_user_id])
    raise CanCan::AccessDenied.new(nil, :print_single_barcode, printer) unless user

    ::Ability.new(user).authorize!(:print_single_barcode, printer)
  end
end
