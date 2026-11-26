# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Service::Ticket::WhatsappTemplate::Send, current_user_id: -> { agent.id } do
  subject(:service_result) { described_class.execute(ticket:, **params) }

  let(:agent)    { create(:agent, groups: [ticket.group]) }
  let(:channel)  { create(:whatsapp_channel) }
  let(:customer) { create(:customer, mobile: '+49 151 1234567') }
  let(:ticket)   { create(:ticket, customer:) }
  let(:params)   { { template_name: 'welcome', language: 'en', parameters: ['Jane'] } }

  let(:templates) do
    [
      Whatsapp::Template.new(id: '1', name: 'welcome', language: 'en', category: 'UTILITY', status: 'APPROVED', components: [{ type: 'BODY', text: 'Hello {{1}}!' }]),
      Whatsapp::Template.new(id: '2', name: 'welcome', language: 'it', category: 'UTILITY', status: 'APPROVED', components: [{ type: 'BODY', text: 'Ciao {{1}}!' }]),
      Whatsapp::Template.new(id: '3', name: 'picture', language: 'en', category: 'UTILITY', status: 'APPROVED', components: [{ type: 'HEADER', format: 'IMAGE' }, { type: 'BODY', text: 'Hi!' }]),
    ]
  end

  before do
    channel

    allow(Service::Channel::Whatsapp::Templates).to receive(:execute).and_return(templates)
  end

  describe '#execute' do
    it 'creates a WhatsApp article of the agent with the rendered template', :aggregate_failures do
      expect(service_result).to have_attributes(
        ticket_id:     ticket.id,
        type:          have_attributes(name: 'whatsapp message'),
        sender:        have_attributes(name: 'Agent'),
        internal:      false,
        content_type:  'text/plain',
        body:          'Hello Jane!',
        created_by_id: agent.id,
        from:          "#{agent.firstname} #{agent.lastname} via #{channel.options[:name]} (#{channel.options[:phone_number]})",
        to:            "#{customer.fullname} (+491511234567)",
      )

      expect(service_result.preferences[:whatsapp][:template]).to eq(
        'name' => 'welcome', 'language' => 'en', 'parameters' => ['Jane'],
      )
    end

    it 'enqueues the delivery of the article', performs_jobs: true do
      expect { service_result }.to have_enqueued_job(CommunicateWhatsappJob)
    end

    it 'remembers the channel, the recipient and the time of the template on the ticket' do
      freeze_time

      service_result

      expect(ticket.reload.preferences[:whatsapp]).to eq(
        'channel_id'         => channel.id,
        'from'               => { 'phone_number' => '491511234567', 'display_name' => customer.fullname },
        'timestamp_template' => Time.zone.now.to_i.to_s,
      )
    end

    it 'keeps the own channel of the ticket' do
      email_channel = create(:email_channel)
      ticket.update!(preferences: { channel_id: email_channel.id })

      service_result

      expect(ticket.reload.preferences).to include('channel_id' => email_channel.id, 'whatsapp' => include('channel_id' => channel.id))
    end

    it 'selects the template by name and language' do
      params[:language] = 'it'

      expect(service_result.body).to eq('Ciao Jane!')
    end

    context 'when the ticket already has a WhatsApp conversation' do
      let(:whatsapp_preferences) do
        { 'from' => { 'phone_number' => '393331234567', 'display_name' => 'Jane' }, 'timestamp_incoming' => '1707921703' }
      end

      let(:ticket) do
        create(:whatsapp_ticket, channel:, customer:).tap do |ticket|
          ticket.preferences[:whatsapp] = whatsapp_preferences
          ticket.save!
        end
      end

      it 'sends to the number of the conversation and only adds the time of the template to the ticket preferences', :aggregate_failures do
        freeze_time

        expect(service_result.to).to eq('Jane (+393331234567)')
        expect(ticket.reload.preferences[:whatsapp]).to eq(whatsapp_preferences.merge('timestamp_template' => Time.zone.now.to_i.to_s))
      end
    end

    context 'when the customer is only known by the WhatsApp user ID' do
      let(:customer) { create(:customer, mobile: nil) }

      before do
        create(:authorization, provider: 'whatsapp', uid: 'DE.123456', username: 'jane.doe', user: customer)
      end

      it 'remembers the user ID as recipient', :aggregate_failures do
        expect(service_result.to).to eq("#{customer.fullname} (jane.doe)")
        expect(ticket.reload.preferences[:whatsapp][:from]).to eq(
          'user_id' => 'DE.123456', 'username' => 'jane.doe', 'display_name' => customer.fullname,
        )
      end
    end

    shared_examples 'failing without an article' do |message|
      it 'raises an error and creates no article', :aggregate_failures do
        expect { service_result }
          .to raise_error(Exceptions::UnprocessableContent, message)
          .and not_change(Ticket::Article, :count)

        expect(ticket.reload.preferences[:whatsapp]).to be_nil
      end
    end

    context 'without a channel' do
      let(:channel) { nil }

      it_behaves_like 'failing without an article', 'No WhatsApp channel is available for this ticket.'
    end

    context 'with several channels and none requested' do
      before { create(:whatsapp_channel) }

      it_behaves_like 'failing without an article', 'No WhatsApp channel is available for this ticket.'
    end

    context 'when the channel of the ticket is inactive' do
      let(:ticket) { create(:whatsapp_ticket, channel:, customer:) }

      before do
        channel.update!(active: false)
        create(:whatsapp_channel)
      end

      it 'raises an error instead of using another channel' do
        expect { service_result }
          .to raise_error(Exceptions::UnprocessableContent, 'No WhatsApp channel is available for this ticket.')
          .and not_change(Ticket::Article, :count)
      end
    end

    context 'with several channels and one requested' do
      let(:other_channel) { create(:whatsapp_channel) }
      let(:params)        { super().merge(channel_id: other_channel.id) }

      it 'uses the requested channel' do
        service_result

        expect(ticket.reload.preferences[:whatsapp]).to include('channel_id' => other_channel.id)
      end
    end

    context 'when the customer has no usable mobile number' do
      let(:customer) { create(:customer, mobile: '0151 1234567') }

      it_behaves_like 'failing without an article', 'The customer has neither a mobile number in international format nor a WhatsApp user ID.'
    end

    context 'with an unknown template' do
      let(:params) { super().merge(template_name: 'unknown') }

      it_behaves_like 'failing without an article', 'The WhatsApp message template is not available.'
    end

    context 'with a template hidden from the agents' do
      before do
        channel.options[:template_hidden] = ['welcome']
        channel.save!
      end

      it_behaves_like 'failing without an article', 'The WhatsApp message template is not available.'
    end

    context 'with a template that can not be sent' do
      let(:params) { { template_name: 'picture', language: 'en' } }

      it_behaves_like 'failing without an article', 'The WhatsApp message template is not available.'
    end

    context 'with too few parameters' do
      let(:params) { super().merge(parameters: []) }

      it_behaves_like 'failing without an article', 'The parameters of the WhatsApp message template are incomplete.'
    end

    context 'with a blank parameter' do
      let(:params) { super().merge(parameters: ['  ']) }

      it_behaves_like 'failing without an article', 'The parameters of the WhatsApp message template are incomplete.'
    end

    context 'with a blank parameter which may be left empty' do
      let(:params) { { template_name: 'order', language: 'en', parameters: ['Jane', ' '] } }

      let(:templates) do
        [Whatsapp::Template.new(id: '4', name: 'order', language: 'en', category: 'UTILITY', status: 'APPROVED', components: [{ type: 'BODY', text: 'Hello {{1}}!{{2}}' }])]
      end

      before do
        channel.options[:template_parameters] = { 'order' => [{ 'value' => '', 'optional' => false }, { 'value' => '', 'optional' => true }] }
        channel.save!
      end

      it 'creates the article without the parameter', :aggregate_failures do
        expect(service_result.body).to eq('Hello Jane!')
        expect(service_result.preferences[:whatsapp][:template]).to include('parameters' => ['Jane', ''])
      end

      context 'when a required parameter is blank too' do
        let(:params) { super().merge(parameters: ['', '']) }

        it_behaves_like 'failing without an article', 'The parameters of the WhatsApp message template are incomplete.'
      end
    end

    context 'with too many parameters' do
      let(:params) { super().merge(parameters: %w[Jane Doe]) }

      it_behaves_like 'failing without an article', 'The parameters of the WhatsApp message template are incomplete.'
    end
  end
end
