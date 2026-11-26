# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Whatsapp::Outgoing::Message::Template do
  let(:instance) { described_class.new(**params) }

  let(:params) do
    {
      access_token:     Faker::Omniauth.unique.facebook[:credentials][:token],
      phone_number_id:  Faker::Number.unique.number(digits: 15),
      recipient_number: Faker::PhoneNumber.unique.cell_phone_in_e164,
    }
  end

  describe '.deliver' do
    let(:message_id)   { "wamid.#{Faker::Crypto.unique.sha1}==" }
    let(:messages_api) { instance_double(WhatsappSdk::Api::Messages, send_template: internal_response) }
    let(:parameters)   { %w[Jane A-42] }

    let(:internal_response) do
      Struct.new(:messages).new([Struct.new(:id).new(message_id)])
    end

    let(:body_components) do
      [{ type: 'body', parameters: [{ type: 'text', text: 'Jane' }, { type: 'text', text: 'A-42' }] }]
    end

    before do
      allow(WhatsappSdk::Api::Messages).to receive(:new).and_return(messages_api)
    end

    it 'returns sent message id' do
      expect(instance.deliver(name: 'welcome', language: 'en', parameters:)).to eq({ id: message_id })
    end

    it 'sends the template with the body parameters to the phone number' do
      instance.deliver(name: 'welcome', language: 'en', parameters:)

      expect(messages_api).to have_received(:send_template).with(
        sender_id:        params[:phone_number_id].to_i,
        recipient_number: params[:recipient_number].to_i,
        recipient:        nil,
        name:             'welcome',
        language:         'en',
        components_json:  body_components,
      )
    end

    context 'with a parameter left empty on purpose' do
      it 'sends a zero width space, because empty parameters are rejected' do
        instance.deliver(name: 'welcome', language: 'en', parameters: ['Jane', ''])

        expect(messages_api).to have_received(:send_template).with(
          include(components_json: [{ type: 'body', parameters: [{ type: 'text', text: 'Jane' }, { type: 'text', text: "\u200B" }] }])
        )
      end
    end

    context 'without parameters' do
      it 'sends the template without components' do
        instance.deliver(name: 'welcome', language: 'en')

        expect(messages_api).to have_received(:send_template).with(include(components_json: []))
      end
    end

    context 'with a BSUID recipient' do
      let(:bsuid)  { "MY.#{Faker::Number.unique.number(digits: 15)}" }
      let(:params) { super().except(:recipient_number).merge(recipient: bsuid) }

      it 'sends to the BSUID without a phone number' do
        instance.deliver(name: 'welcome', language: 'en')

        expect(messages_api).to have_received(:send_template).with(include(recipient_number: nil, recipient: bsuid))
      end
    end

    context 'with unsuccessful response' do
      before do
        exception = WhatsappSdk::Api::Responses::HttpResponseError.new(
          body:        { 'error' => { 'message' => 'error message' } },
          http_status: 500,
        )
        allow(messages_api).to receive(:send_template).and_raise(exception)
      end

      it 'raises an error' do
        expect { instance.deliver(name: 'welcome', language: 'en') }.to raise_error(Whatsapp::Client::CloudAPIError, 'error message')
      end
    end
  end
end
