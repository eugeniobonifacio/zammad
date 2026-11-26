# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Service::Channel::Whatsapp::TemplateMapping::Show do
  subject(:service_result) { described_class.execute(channel:) }

  let(:channel) { create(:whatsapp_channel) }

  let(:templates) do
    [
      Whatsapp::Template.new(id: '1', name: 'welcome', language: 'en', category: 'UTILITY', status: 'APPROVED', components: [{ type: 'BODY', text: 'Hello {{1}}, this is {{2}}.' }]),
      Whatsapp::Template.new(id: '2', name: 'welcome', language: 'it', category: 'UTILITY', status: 'APPROVED', components: [{ type: 'BODY', text: 'Ciao {{1}}, sono {{2}}.' }]),
      Whatsapp::Template.new(id: '3', name: 'thanks', language: 'en', category: 'UTILITY', status: 'APPROVED', components: [{ type: 'BODY', text: 'Thank you!' }]),
      Whatsapp::Template.new(id: '4', name: 'picture', language: 'en', category: 'UTILITY', status: 'APPROVED', components: [{ type: 'HEADER', format: 'IMAGE' }, { type: 'BODY', text: 'Hi!' }]),
    ]
  end

  before do
    allow(Service::Channel::Whatsapp::Templates).to receive(:execute).and_return(templates)
  end

  describe '#execute' do
    let(:blank_parameter) { { value: '', optional: false } }

    it 'returns the sendable templates once per name, with the text of each language and blank parameters' do
      expect(service_result).to eq(
        [
          {
            name:            'welcome',
            variants:        [{ language: 'en', body: 'Hello {{1}}, this is {{2}}.' }, { language: 'it', body: 'Ciao {{1}}, sono {{2}}.' }],
            hidden:          false,
            parameter_count: 2,
            parameters:      [blank_parameter, blank_parameter],
          },
          { name: 'thanks', variants: [{ language: 'en', body: 'Thank you!' }], hidden: false, parameter_count: 0, parameters: [] },
        ]
      )
    end

    context 'with a hidden template' do
      before do
        channel.options[:template_hidden] = ['thanks']
        channel.save!
      end

      it 'still returns it, marked as hidden' do
        expect(service_result).to contain_exactly(include(name: 'welcome', hidden: false), include(name: 'thanks', hidden: true))
      end
    end

    context 'with a stored mapping' do
      before do
        channel.options[:template_parameters] = {
          'welcome' => [{ 'value' => 'Jane', 'optional' => false }, { 'value' => '', 'optional' => true }],
          'gone'    => [{ 'value' => 'x', 'optional' => false }],
        }
        channel.save!
      end

      it 'returns the stored parameters' do
        expect(service_result.first).to include(
          name:       'welcome',
          parameters: [{ value: 'Jane', optional: false }, { value: '', optional: true }],
        )
      end

      context 'when it holds fewer parameters than the template has' do
        before do
          channel.options[:template_parameters] = { 'welcome' => ['Jane'] }
          channel.save!
        end

        it 'pads them to the number of parameters and accepts plain values' do
          expect(service_result.first).to include(parameters: [{ value: 'Jane', optional: false }, { value: '', optional: false }])
        end
      end
    end
  end
end
