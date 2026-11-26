# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Service::Channel::Whatsapp::Templates do
  subject(:service_result) { described_class.execute(channel:) }

  let(:channel) { create(:whatsapp_channel) }

  let(:templates) do
    [
      Whatsapp::Template.new(id: '1', name: 'welcome', language: 'en', category: 'UTILITY', status: 'APPROVED', components: [{ type: 'BODY', text: 'Hello {{1}}!' }]),
      Whatsapp::Template.new(id: '2', name: 'offer', language: 'en', category: 'MARKETING', status: 'REJECTED', components: [{ type: 'BODY', text: 'Hi!' }]),
    ]
  end

  let(:account_templates) { instance_double(Whatsapp::Account::Templates, all: templates) }

  before do
    allow(Whatsapp::Account::Templates).to receive(:new).and_return(account_templates)
  end

  describe '#execute' do
    it 'returns the approved templates only' do
      expect(service_result.map(&:to_h)).to match([include(name: 'welcome', body: 'Hello {{1}}!', parameter_count: 1)])
    end

    it 'uses the credentials of the channel' do
      service_result

      expect(Whatsapp::Account::Templates).to have_received(:new)
        .with(business_id: channel.options[:business_id], access_token: channel.options[:access_token])
    end

    it 'caches the templates of a channel' do
      2.times { described_class.execute(channel:) }

      expect(account_templates).to have_received(:all).once
    end

    it 'fetches the templates again after the channel was changed' do
      described_class.execute(channel:)
      travel 1.minute
      channel.update!(options: channel.options.merge(access_token: 'changed'))
      described_class.execute(channel:)

      expect(account_templates).to have_received(:all).twice
    end

    context 'when the Cloud API fails' do
      before do
        allow(account_templates).to receive(:all).and_raise(Whatsapp::Client::CloudAPIError.new('error message', nil))
      end

      it 'raises an error for the user' do
        expect { service_result }.to raise_error(Exceptions::UnprocessableContent, 'error message')
      end
    end
  end
end
