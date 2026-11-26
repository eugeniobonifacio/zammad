# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

module Service::Channel::Whatsapp
  # Returns the approved message templates of the business account of a WhatsApp channel.
  class Templates < Service::Base
    CACHE_TTL = 5.minutes

    attr_reader :channel

    def self.cache_key(channel)
      "#{name}::#{channel.id}::#{channel.updated_at.to_f}"
    end

    def initialize(channel:)
      @channel = channel
    end

    def execute
      cached_attributes
        .map { |attributes| ::Whatsapp::Template.new(**attributes) }
        .select(&:approved?)
    end

    private

    # Plain attributes are cached instead of the objects, to not depend on their class layout.
    def cached_attributes
      Rails.cache.fetch(self.class.cache_key(channel), expires_in: CACHE_TTL) do
        fetch_templates.map(&:attributes)
      end
    end

    def fetch_templates
      ::Whatsapp::Account::Templates
        .new(**channel.options.slice(:business_id, :access_token).symbolize_keys)
        .all
    rescue ::Whatsapp::Client::CloudAPIError => e
      raise Exceptions::UnprocessableContent, e.message
    end
  end
end
