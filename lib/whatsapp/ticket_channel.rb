# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Resolves the WhatsApp channel of a ticket.
#
# Tickets created via WhatsApp keep it in `preferences[:channel_id]`. Tickets of
#   other channels a WhatsApp conversation was started from keep it in
#   `preferences[:whatsapp][:channel_id]`, since `channel_id` belongs to their
#   own channel there.
module Whatsapp::TicketChannel
  AREA = 'WhatsApp::Business'.freeze

  def self.id(ticket)
    ticket.preferences.dig(:whatsapp, :channel_id).presence || ticket.preferences[:channel_id]
  end

  def self.find(ticket)
    channel_id = id(ticket)
    return if channel_id.blank?

    Channel.find_by(id: channel_id, area: AREA)
  end
end
