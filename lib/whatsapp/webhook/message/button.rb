# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class Whatsapp::Webhook::Message::Button < Whatsapp::Webhook::Message
  private

  def body
    "<p>🟦 <i>#{message[:text]}</i></p>"
  end

  def content_type
    'text/html'
  end

  def type
    :button
  end
end
