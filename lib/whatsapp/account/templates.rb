# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class Whatsapp::Account::Templates < Whatsapp::Client
  # The Cloud API returns the templates in pages, only the first one is fetched.
  LIMIT = 250

  attr_reader :templates_api, :business_id

  def initialize(access_token:, business_id: nil)
    super(access_token:)

    @business_id = business_id
    @templates_api = WhatsappSdk::Api::Templates.new client
  end

  def all
    raise ArgumentError, __("The required parameter 'business_id' is missing.") if business_id.nil?

    templates = templates_api.list(business_id: business_id.to_i, limit: LIMIT).records

    Array(templates).map do |template|
      Whatsapp::Template.new(
        id:         template.id,
        name:       template.name,
        language:   template.language,
        category:   template.category,
        status:     template.status,
        components: template.components_json,
      )
    end
  rescue WhatsappSdk::Api::Responses::HttpResponseError => e
    handle_error(response: e)
  end
end
