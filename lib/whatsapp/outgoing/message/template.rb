# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class Whatsapp::Outgoing::Message::Template < Whatsapp::Outgoing::Message
  # The Cloud API rejects empty parameters. A parameter which is left empty on
  #   purpose is sent as a zero width space, which is not visible in the message.
  BLANK_PARAMETER = "\u200B".freeze

  def deliver(name:, language:, parameters: [])
    response = messages_api.send_template(
      sender_id:       phone_number_id.to_i,
      **recipient_params,
      name:,
      language:,
      components_json: components(parameters),
    )

    handle_response(response:)
  rescue WhatsappSdk::Api::Responses::HttpResponseError => e
    handle_error(response: e)
  end

  private

  # Only the text parameters of the body are supported, see Whatsapp::Template#sendable?.
  def components(parameters)
    return [] if parameters.blank?

    [
      {
        type:       'body',
        parameters: parameters.map { |text| { type: 'text', text: text.to_s.presence || BLANK_PARAMETER } },
      },
    ]
  end
end
