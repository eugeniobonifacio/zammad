# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Ticket::Article::AddsMetadataWhatsapp do
  let(:agent)  { create(:agent) }
  let(:ticket) do
    article = create(:whatsapp_article, :inbound)

    article.ticket
  end
  let(:channel) { Channel.lookup(id: ticket.preferences['channel_id']) }
  let(:ticket_whatsapp_from) { ticket.preferences.dig('whatsapp', 'from') }

  context 'when agent creates whatsapp reply article' do
    subject(:article) { create(:ticket_article, sender_name: 'Agent', type_name: 'whatsapp message', ticket: ticket, created_by_id: agent.id, updated_by_id: agent.id) }

    it 'adds agent name and channel name in from' do
      expect(article.from).to eq("#{agent.firstname} #{agent.lastname} via #{channel.options[:name]} (#{channel.options[:phone_number]})")
    end

    it 'adds correct to value' do
      expect(article.to).to eq("#{ticket_whatsapp_from[:display_name]} (+#{ticket_whatsapp_from[:phone_number]})")
    end

    context 'when the WhatsApp conversation was started from a ticket of another channel' do
      let(:channel) { create(:whatsapp_channel) }

      let(:ticket) do
        create(:ticket, preferences: {
                 channel_id: create(:email_channel).id,
                 whatsapp:   { channel_id: channel.id, from: { phone_number: '491511234567', display_name: 'Jane Doe' } },
               })
      end

      it 'uses the WhatsApp channel and the recipient of the conversation', :aggregate_failures do
        expect(article.from).to eq("#{agent.firstname} #{agent.lastname} via #{channel.options[:name]} (#{channel.options[:phone_number]})")
        expect(article.to).to eq('Jane Doe (+491511234567)')
      end
    end

    context 'when the ticket belongs to another channel only' do
      let(:ticket) { create(:ticket, preferences: { channel_id: create(:email_channel).id }) }

      it 'does not add metadata of the other channel', :aggregate_failures do
        expect(article.from).not_to include(' via ')
        expect(article.to).not_to include('(+')
      end
    end

    context 'when the customer has no phone number' do
      let(:ticket) do
        create(:whatsapp_article, :inbound, from_phone_number: nil, from_user_id: 'MY.644848465702660', from_username:).ticket
      end

      context 'with a username' do
        let(:from_username) { 'jane.doe' }

        it 'uses the username in to' do
          expect(article.to).to eq("#{ticket_whatsapp_from[:display_name]} (jane.doe)")
        end
      end

      context 'without a username' do
        let(:from_username) { nil }

        it 'uses the BSUID in to' do
          expect(article.to).to eq("#{ticket_whatsapp_from[:display_name]} (MY.644848465702660)")
        end
      end
    end

    context 'when agent is system user' do
      let(:agent) { User.lookup(id: 1) }

      it 'adds agent name and channel name in from' do
        expect(article.from).to eq("#{channel.options[:name]} (#{channel.options[:phone_number]})")
      end
    end

  end
end
