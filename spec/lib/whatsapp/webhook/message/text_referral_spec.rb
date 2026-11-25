# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Whatsapp::Webhook::Message::Text, :aggregate_failures, current_user_id: 1 do
  describe '#process' do
    let(:channel) { create(:whatsapp_channel, welcome: 'W' * 120) }

    let(:from) do
      {
        phone: Faker::PhoneNumber.cell_phone_in_e164.delete('+'),
        name:  Faker::Name.unique.name,
      }
    end

    let(:referral)     { { source_url: 'https://www.google.com/', media_type: 'image' } }
    let(:message_body) { 'Hello, world!' }

    let(:json) do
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
                id:        'wamid.HBgNNDkxNTE1NjA4MDY5OBUCABIYFjNFQjBDMUM4M0I5NDRFNThBMUQyMjYA',
                timestamp: '1707921703',
                text:      {
                  body: message_body,
                },
                type:      'text',
              }],
            },
            field: 'messages',
          }],
        }],
      }.to_json
    end

    let(:data) { JSON.parse(json).deep_symbolize_keys }

    context 'when all data is valid' do
      it 'creates a user' do
        expect { described_class.new(data:, channel:).process }.to change(User, :count).by(1)
      end

      it 'creates a ticket + an article' do
        described_class.new(data:, channel:).process

        expect(Ticket.last).to have_attributes(
          title:    "#{from[:name]} (+#{from[:phone]}) via WhatsApp",
          group_id: channel.group_id,
        )
        expect(Ticket.last.preferences).to include(
          channel_id:   channel.id,
          channel_area: channel.area,
          whatsapp:     {
            from:               {
              phone_number: from[:phone],
              display_name: from[:name],
            },
            timestamp_incoming: '1707921703',
          },
        )

        expect(Ticket::Article.second_to_last).to have_attributes(
          content_type: 'text/html',
        )

        expect(Ticket::Article.second_to_last.body).to include('Hello, world!')
          .and include('href')
          .and include('https://www.google.com/')

        expect(Ticket::Article.second_to_last.preferences).to include(
          whatsapp: {
            entry_id:   '222259550976437',
            message_id: 'wamid.HBgNNDkxNTE1NjA4MDY5OBUCABIYFjNFQjBDMUM4M0I5NDRFNThBMUQyMjYA',
            type:       'text',
          }
        )

        # Welcome article
        expect(Ticket::Article.last).to have_attributes(
          # truncated subject
          subject:      "#{'W' * 99}…",
          body:         'W' * 120,
          content_type: 'text/plain',
        )
      end
    end

    context 'when the text has several lines and special characters' do
      let(:message_body) { "First line\nSecond <b>line</b> & more" }

      it 'keeps line breaks and does not interpret the text as HTML' do
        described_class.new(data:, channel:).process

        expect(Ticket::Article.second_to_last).to have_attributes(
          content_type: 'text/html',
          body:         include('https://www.google.com/</a>')
            .and(include('First line<br>Second &lt;b&gt;line&lt;/b&gt; &amp; more'))
        )
      end
    end

    context 'when the referral comes from a video ad' do
      let(:referral) { { source_url: 'https://www.google.com/', media_type: 'video' } }

      it 'shows the referral link' do
        described_class.new(data:, channel:).process

        expect(Ticket::Article.second_to_last).to have_attributes(
          content_type: 'text/html',
          body:         include('https://www.google.com/</a>').and(include('Hello, world!'))
        )
      end
    end

    context 'when the referral has a headline and a text' do
      let(:referral) { { source_url: 'https://www.google.com/', media_type: 'image', headline: 'Our <offer>', body: "Only today\n50% off" } }

      it 'shows them below the link' do
        described_class.new(data:, channel:).process

        expect(Ticket::Article.second_to_last).to have_attributes(
          content_type: 'text/html',
          body:         include('https://www.google.com/</a><br><b>Our &lt;offer&gt;</b><br>Only today<br>50% off</p>')
            .and(include('Hello, world!'))
        )
      end
    end

    context 'when the referral has a headline but no source url' do
      let(:referral) { { media_type: 'image', headline: 'Our offer' } }

      it 'shows the headline without a link' do
        described_class.new(data:, channel:).process

        expect(Ticket::Article.second_to_last).to have_attributes(
          content_type: 'text/html',
          body:         include('<b>Our offer</b>').and(include('Hello, world!')).and(not_include('href'))
        )
      end
    end

    context 'when the referral has no information to show' do
      let(:referral)     { { media_type: 'image', source_type: 'ad' } }
      let(:message_body) { "First line\nSecond line" }

      it 'keeps the article as plain text' do
        described_class.new(data:, channel:).process

        expect(Ticket::Article.second_to_last).to have_attributes(
          content_type: 'text/plain',
          body:         message_body,
        )
      end
    end
  end
end
