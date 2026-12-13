class Endpoints::Printer < NonCrudEndpoints
    self.desc 'Printer', :print_single_barcode, {
        post: {
            summary: "Print a single barcode",
            description: "Print a single barcode",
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
                    description: "The openAPI json schema for this action",
                    content: {
                        "application/json": {
                            schema: {
                                type: "object",
                                properties: {
                                    info: { type: "string" }
                                }
                            }
                        }
                    }
                },
                501 => {
                    error: :string,
                }
            }
        }
    }
    def print_single_barcode params
        # Example Usage:
        # item = ::Item.joins(:projects).where(projects: {id: params[:order_id].to_i}).first
        # printer = ::Printer.where(supplier_id: current_user.supplier_id, default: true).first
        # single_text = "#{printer.print_template.template.gsub("%DESCRIPTION%", item.description)}"
        # text = single_text * params[:quantity].to_i
        # # Preso l'ordine mi recupero l'item e ne stampo la quantità richiesta
        # ::PrintJob.perform_later('192.168.0.1', 9100, "We all love DJ")

        printer = Printer.find(params[:id])
        authorize_caller!(params, printer)
        # Each non-blank line of the translation matrix names a placeholder "$<name>" in the
        # template, replaced by the request's parameter of the same name (empty when missing).
        placeholders = printer.print_template.translation_matrix.to_s.lines.map(&:strip).reject(&:blank?)
        result = placeholders.inject(printer.print_template.template.dup) do |text, placeholder|
            value = params[placeholder].to_s
            text.gsub("$#{placeholder}") { value } # block form: backslashes in the value stay literal
        end
        ::PrintJob.perform_later(printer.ip, printer.port, result)
        return { info: "Print job sent in background to #{printer.ip} on port #{printer.port}" }, 200
    end

    private

    # model_driven_api checks no ability for custom actions unless its authorize_custom_actions
    # setting is on, so the action authorizes its caller itself (PRN-001): the user model_driven_api
    # put in params[:current_user_id], against the host's Ability. CanCan::AccessDenied is a 403.
    def authorize_caller!(params, printer)
        user = ::User.find_by(id: params[:current_user_id])
        raise CanCan::AccessDenied.new(nil, :print_single_barcode, printer) unless user

        ::Ability.new(user).authorize!(:print_single_barcode, printer)
    end
end