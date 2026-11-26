# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Channel::Driver::Whatsapp do
  subject(:driver) { described_class.new }

  let(:options) { { access_token: 'token', phone_number_id: '123' } }

  describe '#deliver' do
    context 'with a message template' do
      let(:message) { instance_double(Whatsapp::Outgoing::Message::Template, deliver: { id: 'wamid.1' }) }

      let(:attr) do
        {
          message_type:     'template',
          recipient_number: '491511234567',
          template:         { 'name' => 'welcome', 'language' => 'en', 'parameters' => ['Jane'] },
        }
      end

      before do
        allow(Whatsapp::Outgoing::Message::Template).to receive(:new).and_return(message)
      end

      it 'delivers the template by its name, language and parameters', :aggregate_failures do
        expect(driver.deliver(options, attr)).to eq(id: 'wamid.1')

        expect(Whatsapp::Outgoing::Message::Template).to have_received(:new)
          .with(access_token: 'token', phone_number_id: '123', recipient_number: '491511234567', recipient: nil)
        expect(message).to have_received(:deliver).with(name: 'welcome', language: 'en', parameters: ['Jane'])
      end
    end

    context 'with a text message' do
      let(:message) { instance_double(Whatsapp::Outgoing::Message::Text, deliver: { id: 'wamid.2' }) }

      before do
        allow(Whatsapp::Outgoing::Message::Text).to receive(:new).and_return(message)
      end

      it 'delivers the body' do
        driver.deliver(options, { message_type: 'text', recipient_number: '491511234567', body: 'Hello' })

        expect(message).to have_received(:deliver).with(body: 'Hello')
      end
    end

    context 'when in import mode' do
      before { Setting.set('import_mode', true) }

      it 'does not deliver anything' do
        expect(driver.deliver(options, { message_type: 'text', body: 'Hello' })).to be(true)
      end
    end
  end
end
