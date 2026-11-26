# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Returns everything needed to offer the WhatsApp message templates for a ticket:
#   the available channels, the recipient and the templates of the channel in use.
class Service::Ticket::WhatsappTemplate::Options < Service::Ticket::WhatsappTemplate::Base
  def initialize(ticket:, channel_id: nil)
    @ticket     = ticket
    @channel_id = channel_id
  end

  def execute
    {
      channels:   channels.map { |elem| channel_attributes(elem) },
      channel_id: channel&.id,
      recipient:  recipient_label,
      language:   preferred_language,
      templates:  templates.select(&:sendable?).map { |template| template_attributes(template) },
    }
  end

  private

  # The language the templates are offered in first: the one of the customer,
  #   otherwise the one of the agent, if any template exists in it.
  def preferred_language
    languages = templates.select(&:sendable?).map(&:language).uniq

    [customer&.preferences&.dig(:locale), current_user&.locale].compact_blank.each do |locale|
      language = matching_language(languages, locale.downcase)

      return language if language
    end

    nil
  end

  # Templates use language codes like `en` or `en_US`, locales look like `en-us`.
  def matching_language(languages, locale)
    languages.find { |language| language.downcase.tr('_', '-') == locale } ||
      languages.find { |language| language.downcase.split('_').first == locale.split('-').first }
  end

  def template_attributes(template)
    template.to_h.merge(
      parameters:          default_parameters(template),
      optional_parameters: optional_parameters(template),
    )
  end

  def channel_attributes(channel)
    {
      id:           channel.id,
      name:         channel.options[:name],
      phone_number: channel.options[:phone_number],
    }
  end
end
