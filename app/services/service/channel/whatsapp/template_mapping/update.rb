# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

module Service::Channel::Whatsapp::TemplateMapping
  # Stores the settings of the message templates of a WhatsApp channel: a list of
  #   parameters per template name and the names of the hidden templates, see the
  #   Show service.
  #
  # Only the settings of the given template names are replaced. Templates which are
  #   not listed keep theirs: a template may be missing from the list for a while,
  #   e.g. as long as a change of it is in review.
  class Update < Service::Base
    attr_reader :channel, :names, :mapping, :hidden

    def initialize(channel:, names:, mapping:, hidden: [])
      @channel = channel
      @names   = names.is_a?(Array) ? names.map(&:to_s) : []
      @mapping = mapping
      @hidden  = hidden
    end

    def execute
      channel.options[:template_parameters] = Show.mapping(channel).except(*names).transform_values { |parameters| parameters.map(&:stringify_keys) }.merge(sanitized_mapping)
      channel.options[:template_hidden]     = (Show.hidden(channel) - names) | sanitized_hidden
      channel.save!

      channel
    end

    private

    # Templates without any setting are not stored, anything but a list of parameters is ignored.
    def sanitized_mapping
      mapping.to_h.each_with_object({}) do |(name, parameters), result|
        next if names.exclude?(name.to_s) || !parameters.is_a?(Array)

        parameters = parameters.map { |parameter| sanitized_parameter(parameter) }
        next if parameters.all? { |parameter| parameter['value'].blank? && !parameter['optional'] }

        result[name.to_s] = parameters
      end
    end

    def sanitized_hidden
      return [] if !hidden.is_a?(Array)

      hidden.map(&:to_s).uniq & names
    end

    def sanitized_parameter(parameter)
      parameter = Show.normalize(parameter)

      { 'value' => parameter[:value].strip, 'optional' => parameter[:optional] }
    end
  end
end
