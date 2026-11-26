# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Service::Ticket::WhatsappTemplate::Options, current_user_id: -> { agent.id } do
  subject(:service_result) { described_class.execute(ticket:, **params) }

  let(:agent)    { create(:agent, firstname: 'Max') }
  let(:params)   { {} }
  let(:channel)  { create(:whatsapp_channel) }
  let(:customer) { create(:customer, mobile: '+49 151 1234567') }
  let(:ticket)   { create(:ticket, customer:) }

  let(:templates) do
    [
      Whatsapp::Template.new(id: '1', name: 'welcome', language: 'en', category: 'UTILITY', status: 'APPROVED', components: [{ type: 'BODY', text: 'Hello {{1}}!' }]),
      Whatsapp::Template.new(id: '2', name: 'picture', language: 'en', category: 'UTILITY', status: 'APPROVED', components: [{ type: 'HEADER', format: 'IMAGE' }, { type: 'BODY', text: 'Hi!' }]),
    ]
  end

  before do
    channel

    allow(Service::Channel::Whatsapp::Templates).to receive(:execute).and_return(templates)
  end

  describe '#execute' do
    it 'returns the channel, the recipient and the sendable templates' do
      expect(service_result).to match(
        channels:   [{ id: channel.id, name: channel.options[:name], phone_number: channel.options[:phone_number] }],
        channel_id: channel.id,
        recipient:  '+491511234567',
        language:   'en',
        templates:  [include(name: 'welcome', sendable: true, parameters: [''], optional_parameters: [false])],
      )
    end

    context 'with a template hidden from the agents' do
      before do
        channel.options[:template_hidden] = ['welcome']
        channel.save!
      end

      it 'does not return it' do
        expect(service_result).to include(templates: [])
      end
    end

    context 'with templates in several languages' do
      let(:templates) do
        %w[en fr it pt_BR].map do |language|
          Whatsapp::Template.new(id: language, name: 'welcome', language:, category: 'UTILITY', status: 'APPROVED', components: [{ type: 'BODY', text: 'Hello!' }])
        end
      end

      it 'prefers the language of the agent' do
        agent.preferences[:locale] = 'fr-fr'
        agent.save!

        expect(service_result).to include(language: 'fr')
      end

      it 'prefers the language of the customer over the one of the agent' do
        agent.preferences[:locale] = 'fr-fr'
        agent.save!
        customer.preferences[:locale] = 'it-it'
        customer.save!

        expect(service_result).to include(language: 'it')
      end

      it 'matches language codes with a country' do
        customer.preferences[:locale] = 'pt-br'
        customer.save!

        expect(service_result).to include(language: 'pt_BR')
      end

      it 'returns no language if no template exists in it' do
        customer.preferences[:locale] = 'de-de'
        customer.save!
        agent.preferences[:locale] = 'es-es'
        agent.save!

        expect(service_result).to include(language: nil)
      end
    end

    context 'with a parameter mapping of the channel' do
      let(:customer) { create(:customer, mobile: '+49 151 1234567', firstname: 'Jane') }

      let(:templates) do
        [Whatsapp::Template.new(id: '1', name: 'welcome', language: 'en', category: 'UTILITY', status: 'APPROVED', components: [{ type: 'BODY', text: '{{1}} {{2}} {{3}} {{4}} {{5}}' }])]
      end

      before do
        channel.options[:template_parameters] = {
          'welcome' => [
            { 'value' => '#{ticket.customer.firstname}', 'optional' => false }, # rubocop:disable Lint/InterpolationCheck
            { 'value' => '#{user.firstname} from support', 'optional' => false }, # rubocop:disable Lint/InterpolationCheck
            { 'value' => 'fixed text', 'optional' => false },
            { 'value' => '#{ticket.unknown}', 'optional' => true }, # rubocop:disable Lint/InterpolationCheck
          ],
        }
        channel.save!
      end

      it 'returns the values of the variables for this ticket and agent as default parameters' do
        expect(service_result[:templates].first[:parameters]).to eq(['Jane', 'Max from support', 'fixed text', '', ''])
      end

      context 'when a variable of a value with further text can not be resolved' do
        before do
          channel.options[:template_parameters] = {
            'welcome' => [
              { 'value' => 'Order #{ticket.organization.name} / #{ticket.number}' }, # rubocop:disable Lint/InterpolationCheck
              { 'value' => '-' },
            ],
          }
          channel.save!
        end

        it 'leaves the whole value blank, but keeps a plain dash' do
          expect(service_result[:templates].first[:parameters]).to eq(['', '-', '', '', ''])
        end
      end

      context 'when the values ask for data which is not meant for agents' do
        before do
          channel.options[:template_parameters] = {
            'welcome' => [
              { 'value' => '#{user.password}' }, # rubocop:disable Lint/InterpolationCheck
              { 'value' => '#{ticket.customer.password}' }, # rubocop:disable Lint/InterpolationCheck
              { 'value' => '#{config.application_secret}' }, # rubocop:disable Lint/InterpolationCheck
              { 'value' => '<%= Setting.get("application_secret") %>' },
            ],
          }
          channel.save!
        end

        it 'does not disclose it', :aggregate_failures do
          parameters = service_result[:templates].first[:parameters]

          expect(parameters.first(3)).to eq(['', '', ''])
          expect(parameters[3]).not_to include(Setting.get('application_secret'))
        end
      end

      context 'when a value can not be rendered' do
        before do
          allow(NotificationFactory::Renderer).to receive(:new).and_raise(StandardError, 'broken')
        end

        it 'leaves the parameters blank' do
          expect(service_result[:templates].first[:parameters]).to eq(['', '', '', '', ''])
        end
      end

      it 'returns which parameters may be left empty' do
        expect(service_result[:templates].first[:optional_parameters]).to eq([false, false, false, true, false])
      end
    end

    context 'when the customer has a mobile number without country code' do
      let(:customer) { create(:customer, mobile: '0151 1234567') }

      it 'returns no recipient' do
        expect(service_result).to include(recipient: nil)
      end
    end

    context 'when the mobile number starts with 00' do
      let(:customer) { create(:customer, mobile: '0049 (151) 123-4567') }

      it 'returns the number in international format' do
        expect(service_result).to include(recipient: '+491511234567')
      end
    end

    context 'when the customer is only known by the WhatsApp user ID' do
      let(:customer) { create(:customer, mobile: nil) }

      before do
        create(:authorization, provider: 'whatsapp', uid: 'DE.123456', username: 'jane.doe', user: customer)
      end

      it 'returns the username as recipient' do
        expect(service_result).to include(recipient: 'jane.doe')
      end
    end

    context 'when the ticket already has a WhatsApp conversation' do
      let(:ticket) do
        create(:whatsapp_ticket, channel:, customer:).tap do |ticket|
          ticket.preferences[:whatsapp] = { from: { phone_number: '393331234567', display_name: 'Jane' } }
          ticket.save!
        end
      end

      it 'returns the number of the conversation' do
        expect(service_result).to include(recipient: '+393331234567')
      end
    end

    context 'with several channels' do
      let(:other_channel) { create(:whatsapp_channel) }

      before do
        other_channel
      end

      it 'returns all channels without preselecting one, and no templates' do
        expect(service_result).to include(
          channels:   contain_exactly(include(id: channel.id), include(id: other_channel.id)),
          channel_id: nil,
          templates:  [],
        )
      end

      context 'when a channel is requested' do
        let(:params) { { channel_id: other_channel.id.to_s } }

        it 'returns the templates of the requested channel', :aggregate_failures do
          expect(service_result).to include(channel_id: other_channel.id, templates: [include(name: 'welcome')])
          expect(Service::Channel::Whatsapp::Templates).to have_received(:execute).with(channel: other_channel)
        end
      end

      context 'when the ticket belongs to a WhatsApp channel' do
        let(:ticket) { create(:whatsapp_ticket, channel:, customer:) }
        let(:params) { { channel_id: other_channel.id } }

        it 'sticks to the channel of the ticket and offers no other one' do
          expect(service_result).to include(channel_id: channel.id, channels: [include(id: channel.id)])
        end

        context 'when that channel is inactive' do
          before { channel.update!(active: false) }

          it 'returns no channel and no templates' do
            expect(service_result).to include(channels: [], channel_id: nil, templates: [])
          end
        end
      end
    end

    context 'without an active channel' do
      let(:channel) { create(:whatsapp_channel, active: false) }

      it 'returns no channel and no templates' do
        expect(service_result).to include(channels: [], channel_id: nil, templates: [])
      end
    end
  end
end
