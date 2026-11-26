# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

module Service::Channel::Whatsapp::TemplateMapping
  # Returns the message templates of a WhatsApp channel which can be sent, together with
  #   the mapping of their parameters. The mapping holds a default value per parameter,
  #   which may contain variables like `#{ticket.customer.firstname}`, and whether the
  #   parameter may be left empty. A template can also be hidden from the agents. All of
  #   this applies to all languages of a template, so the templates are returned once
  #   per name, with the text of each language.
  class Show < Service::Base
    attr_reader :channel

    # The stored mapping of a channel: a list of parameters per template name.
    def self.mapping(channel)
      (channel.options[:template_parameters] || {}).to_h.stringify_keys.transform_values do |parameters|
        Array(parameters).map { |parameter| normalize(parameter) }
      end
    end

    # The names of the templates which are not offered to the agents.
    def self.hidden(channel)
      Array(channel.options[:template_hidden]).map(&:to_s)
    end

    def self.normalize(parameter)
      parameter = parameter.is_a?(Hash) ? parameter.symbolize_keys : { value: parameter }

      { value: parameter[:value].to_s, optional: parameter[:optional] == true }
    end

    def initialize(channel:)
      @channel = channel
    end

    def execute
      sendable_templates.group_by(&:name).map do |name, templates|
        parameter_count = templates.map(&:parameter_count).max

        {
          name:,
          variants:        templates.map { |template| { language: template.language, body: template.body_text } },
          hidden:          hidden.include?(name),
          parameter_count:,
          parameters:      Array.new(parameter_count) { |index| mapping[name]&.at(index) || self.class.normalize(nil) },
        }
      end
    end

    private

    def sendable_templates
      Service::Channel::Whatsapp::Templates.execute(channel:).select(&:sendable?)
    end

    def mapping
      @mapping ||= self.class.mapping(channel)
    end

    def hidden
      @hidden ||= self.class.hidden(channel)
    end
  end
end
