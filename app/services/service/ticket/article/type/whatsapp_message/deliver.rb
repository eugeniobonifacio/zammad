# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class Service::Ticket::Article::Type::WhatsappMessage::Deliver < Service::Ticket::Article::Type::BaseDeliver
  private

  def channel_adapter
    'whatsapp'.freeze
  end

  # The ticket may belong to another channel, if a WhatsApp conversation was started from it.
  def channel_id
    Whatsapp::TicketChannel.id(ticket)
  end

  def check_channel!
    super

    error!(message: "Recipient is missing in ticket.preferences['whatsapp']['from'] (phone_number or user_id) for Ticket.find(#{ticket.id})") if !from_phone_number && !from_user_id
    error!(message: "The message template in article.preferences['whatsapp']['template'] is invalid for Ticket::Article.find(#{article.id})") if template && !valid_template?
  end

  # A phone number keeps the previous behaviour, the BSUID is only used if none is known.
  def deliver_arguments
    {
      body:             article.body,
      attachment:       article.attachments&.first,
      recipient_number: from_phone_number,
      recipient:        from_phone_number ? nil : from_user_id,
      message_type:     message_type,
      template:         template,
    }
  end

  def handle_deliver_result
    article.preferences['whatsapp'] = (article.preferences['whatsapp'] || {}).to_h.merge(message_id: result[:id])
    article.message_id = result[:id]
  end

  def message_type
    return 'template' if template

    media? ? 'media' : 'text'
  end

  # Set if the article is a message template, which is sent by its name and parameters instead of the body.
  def template
    @template ||= article.preferences.dig('whatsapp', 'template')&.to_h&.symbolize_keys&.slice(:name, :language, :parameters)&.reverse_merge(parameters: [])
  end

  def valid_template?
    template[:name].present? && template[:language].present? && template[:parameters].is_a?(Array)
  end

  def media?
    article.attachments&.present?
  end

  def from_phone_number
    @from_phone_number ||= ticket.preferences.dig('whatsapp', 'from', 'phone_number').presence
  end

  def from_user_id
    @from_user_id ||= ticket.preferences.dig('whatsapp', 'from', 'user_id').presence
  end
end
