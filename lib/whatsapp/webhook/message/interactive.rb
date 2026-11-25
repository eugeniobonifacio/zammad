# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Replies to interactive messages: the customer picked a reply button or a list
#   entry of a message sent by the business.
class Whatsapp::Webhook::Message::Interactive < Whatsapp::Webhook::Message
  private

  def body
    lines = [reply[:title], reply[:description]].compact_blank.map(&:text2html)
    lines = [message[:type].to_s.text2html] if lines.blank?

    "<p>🟦 <i>#{lines.join('<br>')}</i></p>"
  end

  # The reply is stored below a key named after its kind, e.g. `button_reply` or `list_reply`.
  def reply
    @reply ||= message[message[:type]&.to_sym] || {}
  end

  def content_type
    'text/html'
  end

  def type
    :interactive
  end

  def article_preferences
    super.merge({ interactive_type: message[:type], reply_id: reply[:id] }.compact)
  end
end
