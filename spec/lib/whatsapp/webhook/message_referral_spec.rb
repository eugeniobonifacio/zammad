# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Whatsapp::Webhook::Message, :aggregate_failures, current_user_id: 1 do
  describe '#process' do
    let(:channel) { create(:whatsapp_channel) }

    let(:from) do
      {
        phone: Faker::PhoneNumber.cell_phone_in_e164.delete('+'),
        name:  Faker::Name.unique.name,
      }
    end

    let(:message_id) { 'wamid.HBgNNDkxNTE1NjA4MDY5OBUCABIYFjNFQjBDMUM4M0I5NDRFNThBMUQyMjYA' }
    let(:article)    { Ticket::Article.find_by(message_id:) }
    let(:referral)   { { source_url: 'https://example.com/ad?id=1&lang=it', media_type: 'image', headline: 'Our offer' } }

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
                referral:  referral,
                from:      from[:phone],
                id:        message_id,
                timestamp: '1707921703',
                type:      type.to_s,
                type =>    content,
              }.compact],
            },
            field: 'messages',
          }],
        }],
      }
    end

    shared_examples 'showing the referral link above the message' do |klass:, expected_content:|
      it 'adds the escaped referral link and keeps the message content' do
        klass.new(data:, channel:).process

        expect(article).to have_attributes(
          content_type: 'text/html',
          body:         include('href="https://example.com/ad?id=1&amp;lang=it"').and(include(expected_content))
        )
      end

      context 'without a referral' do
        let(:referral) { nil }

        it 'does not add a link' do
          klass.new(data:, channel:).process

          expect(article.body).to include(expected_content).and not_include('example.com')
        end
      end
    end

    context 'with a location message' do
      let(:type)    { :location }
      let(:content) { { latitude: 37.4, longitude: -122.1, name: 'Main Street Beach' } }

      it_behaves_like 'showing the referral link above the message', klass: Whatsapp::Webhook::Message::Location, expected_content: 'Main Street Beach'
    end

    context 'with a button message' do
      let(:type)    { :button }
      let(:content) { { payload: 'Yes', text: 'Yes, please' } }

      it_behaves_like 'showing the referral link above the message', klass: Whatsapp::Webhook::Message::Button, expected_content: 'Yes, please'
    end

    context 'with a media message' do
      let(:type)    { :image }
      let(:content) { { mime_type: 'image/jpeg', sha256: 'abc', id: '1870770316696531', caption: 'My beautiful image' } }

      before do
        allow_any_instance_of(Whatsapp::Incoming::Media).to receive(:download).and_return(['content', 'image/jpeg'])
      end

      it_behaves_like 'showing the referral link above the message', klass: Whatsapp::Webhook::Message::Image, expected_content: 'My beautiful image'
    end
  end
end
