# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Whatsapp::Webhook::Message::Text, :aggregate_failures, current_user_id: 1 do
  describe '#process' do
    let(:channel)  { create(:whatsapp_channel) }
    let(:phone)    { '491511234567' }
    let(:customer) { create(:customer, mobile: "+#{phone}") }

    let(:data) do
      {
        object: 'whatsapp_business_account',
        entry:  [{
          id:      '222259550976437',
          changes: [{
            value: {
              messaging_product: 'whatsapp',
              metadata:          {
                display_phone_number: '15551340563',
                phone_number_id:      channel.options[:phone_number_id],
              },
              contacts:          [{
                profile: { name: 'Jane Doe' },
                wa_id:   phone,
              }],
              messages:          [{
                from:      phone,
                id:        'wamid.HBgNNDkxNTE1NjA4MDY5OBUCABIYFjNFQjBDMUM4M0I5NDRFNThBMUQyMjYA',
                timestamp: Time.zone.now.to_i.to_s,
                text:      { body: 'Thanks for your message!' },
                type:      'text',
              }],
            },
            field: 'messages',
          }],
        }],
      }
    end

    def process
      described_class.new(data:, channel:).tap(&:process)
    end

    context 'when a WhatsApp conversation was started from a ticket of another channel' do
      let(:email_channel) { create(:email_channel) }

      let(:ticket) do
        create(:ticket, customer:, preferences: {
                 channel_id: email_channel.id,
                 whatsapp:   { channel_id: channel.id, from: { phone_number: phone, display_name: 'Jane Doe' } },
               })
      end

      before { ticket }

      it 'adds the reply of the customer to that ticket' do
        message = nil

        expect { message = process }.not_to change(Ticket, :count)

        expect(message.ticket).to eq(ticket)
        expect(message.article).to have_attributes(ticket_id: ticket.id, body: 'Thanks for your message!')
      end

      it 'opens the customer service window and keeps the channels of the ticket' do
        process

        expect(ticket.reload.preferences).to include(
          'channel_id' => email_channel.id,
          'whatsapp'   => include('channel_id' => channel.id, 'timestamp_incoming' => be_present),
        )
      end
    end

    context 'when several tickets of the customer hold a WhatsApp conversation' do
      let(:whatsapp_ticket) { create(:whatsapp_ticket, channel:, customer:) }

      let(:linked_ticket) do
        create(:ticket, customer:, preferences: {
                 channel_id: create(:email_channel).id,
                 whatsapp:   { channel_id: channel.id, from: { phone_number: phone, display_name: 'Jane Doe' } },
               })
      end

      before do
        whatsapp_ticket
        travel 1.minute
        linked_ticket
        travel 1.minute
      end

      it 'adds the reply to the most recently used ticket' do
        expect(process.ticket).to eq(linked_ticket)
      end

      it 'follows the ticket which was used last' do
        whatsapp_ticket.touch

        expect(process.ticket).to eq(whatsapp_ticket)
      end
    end

    context 'when the ticket of the customer belongs to another channel only' do
      let(:ticket) { create(:ticket, customer:, preferences: { channel_id: create(:email_channel).id }) }

      before { ticket }

      it 'creates a new ticket' do
        expect { process }.to change(Ticket, :count).by(1)
      end
    end
  end
end
