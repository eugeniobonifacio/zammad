# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Service::Channel::Whatsapp::TemplateMapping::Update, current_user_id: 1 do
  subject(:service_result) { described_class.execute(channel:, names:, mapping:) }

  let(:names) { %w[welcome thanks optional offer] }

  let(:channel) { create(:whatsapp_channel) }

  let(:mapping) do
    {
      'welcome'  => [{ 'value' => ' Jane ', 'optional' => false }, { 'value' => '', 'optional' => true }],
      'thanks'   => [{ 'value' => ' ', 'optional' => false }],
      'optional' => [{ 'value' => '', 'optional' => true }],
      'offer'    => { 'not' => 'a list' },
    }
  end

  describe '#execute' do
    it 'stores the trimmed parameters of the templates which have any setting' do
      service_result

      expect(channel.reload.options[:template_parameters]).to eq(
        'welcome'  => [{ 'value' => 'Jane', 'optional' => false }, { 'value' => '', 'optional' => true }],
        'optional' => [{ 'value' => '', 'optional' => true }],
      )
    end

    it 'keeps the other options of the channel' do
      expect { service_result }.not_to change { channel.reload.options.except('template_parameters', 'template_hidden') }
    end

    it 'stores the names of the hidden templates' do
      described_class.execute(channel:, names:, mapping:, hidden: %w[thanks offer unknown thanks])

      expect(channel.reload.options[:template_hidden]).to eq(%w[thanks offer])
    end

    it 'shows the given templates again if they are not marked as hidden' do
      channel.options[:template_hidden] = ['thanks']
      channel.save!

      service_result

      expect(channel.reload.options[:template_hidden]).to eq([])
    end

    context 'with stored settings' do
      before do
        channel.options[:template_parameters] = {
          'welcome' => [{ 'value' => 'old', 'optional' => false }],
          'thanks'  => [{ 'value' => 'old', 'optional' => false }],
          'paused'  => [{ 'value' => 'kept', 'optional' => true }],
        }
        channel.options[:template_hidden] = %w[thanks paused]
        channel.save!
      end

      it 'replaces the settings of the given templates and keeps the ones of all others', :aggregate_failures do
        described_class.execute(channel:, names: %w[welcome thanks], mapping: {}, hidden: ['welcome'])

        expect(channel.reload.options[:template_parameters]).to eq('paused' => [{ 'value' => 'kept', 'optional' => true }])
        expect(channel.options[:template_hidden]).to contain_exactly('paused', 'welcome')
      end

      it 'changes nothing if no template is given', :aggregate_failures do
        expect { described_class.execute(channel:, names: [], mapping: { 'welcome' => [{ 'value' => 'new' }] }, hidden: []) }
          .not_to change { channel.reload.options.slice('template_parameters', 'template_hidden') }
      end
    end
  end
end
