# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Whatsapp::TicketChannel do
  let(:channel) { create(:whatsapp_channel) }

  context 'with a WhatsApp ticket' do
    let(:ticket) { create(:whatsapp_ticket, channel:) }

    it 'returns the channel of the ticket' do
      expect(described_class.find(ticket)).to eq(channel)
    end
  end

  context 'with a ticket of another channel a WhatsApp conversation was started from' do
    let(:email_channel) { create(:email_channel) }
    let(:ticket)        { create(:ticket, preferences: { channel_id: email_channel.id, whatsapp: { channel_id: channel.id } }) }

    it 'returns the WhatsApp channel' do
      expect(described_class.find(ticket)).to eq(channel)
    end

    it 'returns the id of the WhatsApp channel' do
      expect(described_class.id(ticket)).to eq(channel.id)
    end
  end

  context 'with a ticket of another channel' do
    let(:ticket) { create(:ticket, preferences: { channel_id: create(:email_channel).id }) }

    it 'returns nothing' do
      expect(described_class.find(ticket)).to be_nil
    end
  end

  context 'with a ticket without a channel' do
    let(:ticket) { create(:ticket) }

    it 'returns nothing' do
      expect(described_class.find(ticket)).to be_nil
    end
  end
end
