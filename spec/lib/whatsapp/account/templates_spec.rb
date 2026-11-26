# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Whatsapp::Account::Templates, :aggregate_failures do
  let(:options)  { { access_token: '1234', business_id: '1234' } }
  let(:instance) { described_class.new(**options) }

  describe '.all' do
    before do
      allow_any_instance_of(WhatsappSdk::Api::Templates).to receive(:list).and_return(internal_response)
    end

    let(:internal_response) { Struct.new(:records).new(internal_response_data) }

    let(:internal_response_data) do
      [
        WhatsappSdk::Resource::Template.from_hash(
          'id' => '888', 'status' => 'APPROVED', 'category' => 'UTILITY', 'language' => 'en', 'name' => 'welcome',
          'components' => [{ 'type' => 'BODY', 'text' => 'Hello {{1}}!' }]
        ),
        WhatsappSdk::Resource::Template.from_hash(
          'id' => '999', 'status' => 'REJECTED', 'category' => 'MARKETING', 'language' => 'it', 'name' => 'offer',
          'components' => [{ 'type' => 'BODY', 'text' => 'Ciao!' }]
        ),
      ]
    end

    it 'returns the templates' do
      expect(instance.all.map(&:to_h)).to match([
                                                  include(id: '888', name: 'welcome', language: 'en', body: 'Hello {{1}}!', parameter_count: 1, sendable: true),
                                                  include(id: '999', name: 'offer', language: 'it', body: 'Ciao!', sendable: false),
                                                ])
    end

    it 'asks for the templates of the business account' do
      templates_api = instance_double(WhatsappSdk::Api::Templates, list: internal_response)
      allow(WhatsappSdk::Api::Templates).to receive(:new).and_return(templates_api)

      instance.all

      expect(templates_api).to have_received(:list).with(business_id: 1234, limit: described_class::LIMIT)
    end

    context 'with empty response' do
      let(:internal_response) { Struct.new(:records).new(nil) }

      it 'returns empty array' do
        expect(instance.all).to eq([])
      end
    end

    context 'without business_id' do
      let(:options) { { access_token: '1234' } }

      it 'fails with an error' do
        expect { instance.all }.to raise_error(ArgumentError, "The required parameter 'business_id' is missing.")
      end
    end

    context 'with unsuccessful response' do
      before do
        exception = WhatsappSdk::Api::Responses::HttpResponseError.new(
          body:        { 'error' => { 'message' => 'error message' } },
          http_status: 500,
        )
        allow_any_instance_of(WhatsappSdk::Api::Templates).to receive(:list).and_raise(exception)
      end

      it 'raises an error' do
        expect { instance.all }.to raise_error(Whatsapp::Client::CloudAPIError, 'error message')
      end
    end
  end
end
