# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Whatsapp::Webhook::Message::Interactive, :aggregate_failures, current_user_id: 1 do
  describe '#process' do
    let(:channel)    { create(:whatsapp_channel) }
    let(:message_id) { 'wamid.HBgNNDkxNTE1NjA4MDY5OBUCABIYFjNFQjBDMUM4M0I5NDRFNThBMUQyMjYA' }
    let(:article)    { Ticket::Article.find_by(message_id:) }

    let(:from) do
      {
        phone: Faker::PhoneNumber.cell_phone_in_e164.delete('+'),
        name:  Faker::Name.unique.name,
      }
    end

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
                profile: {
                  name: from[:name],
                },
                wa_id:   from[:phone],
              }],
              messages:          [{
                from:        from[:phone],
                id:          message_id,
                timestamp:   '1707921703',
                interactive: interactive,
                type:        'interactive',
              }],
            },
            field: 'messages',
          }],
        }],
      }
    end

    before do
      described_class.new(data:, channel:).process
    end

    context 'with a reply button' do
      let(:interactive) { { type: 'button_reply', button_reply: { id: 'order-status', title: 'Order <status>' } } }

      it 'creates a ticket and an article with the button title' do
        expect(Ticket.last).to have_attributes(
          title:    "#{from[:name]} (+#{from[:phone]}) via WhatsApp",
          group_id: channel.group_id,
        )

        expect(article).to have_attributes(
          content_type: 'text/html',
          body:         include('🟦').and(include('Order &lt;status&gt;')),
        )
      end

      it 'stores the kind and the id of the reply' do
        expect(article.preferences[:whatsapp]).to include(
          message_id:       message_id,
          type:             'interactive',
          interactive_type: 'button_reply',
          reply_id:         'order-status',
        )
      end
    end

    context 'with a list entry' do
      let(:interactive) { { type: 'list_reply', list_reply: { id: 'returns', title: 'Returns', description: 'Send a product back' } } }

      it 'shows the title and the description' do
        expect(article.body).to include('Returns<br>Send a product back')
      end
    end

    context 'with an unknown kind of reply' do
      let(:interactive) { { type: 'nfm_reply', nfm_reply: { name: 'flow', response_json: '{"a":1}' } } }

      it 'still creates an article, naming the kind of reply' do
        expect(article.body).to include('nfm_reply')
      end
    end
  end
end
