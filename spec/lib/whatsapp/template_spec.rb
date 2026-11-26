# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe Whatsapp::Template do
  subject(:template) do
    described_class.new(id: '123', name: 'welcome', language: 'en', category:, status:, components:)
  end

  let(:category) { 'UTILITY' }
  let(:status)   { 'APPROVED' }

  let(:components) do
    [
      { 'type' => 'HEADER', 'format' => 'TEXT', 'text' => 'Example Corp' },
      { 'type' => 'BODY', 'text' => 'Hello {{1}}, your order {{2}} is ready. Thank you, {{1}}!' },
      { 'type' => 'FOOTER', 'text' => 'Do not reply' },
      { 'type' => 'BUTTONS', 'buttons' => [{ 'type' => 'QUICK_REPLY', 'text' => 'OK' }] },
    ]
  end

  describe '#parameter_count' do
    it 'counts a repeated placeholder once' do
      expect(template.parameter_count).to eq(2)
    end

    context 'without placeholders' do
      let(:components) { [{ 'type' => 'BODY', 'text' => 'Hello!' }] }

      it 'returns zero' do
        expect(template.parameter_count).to eq(0)
      end
    end
  end

  describe '#render' do
    it 'returns header, body with the parameters and footer' do
      expect(template.render(%w[Jane A-42])).to eq("Example Corp\n\nHello Jane, your order A-42 is ready. Thank you, Jane!\n\nDo not reply")
    end

    it 'does not interpret special characters of a parameter' do
      expect(template.render(['\1 {{2}}', 'A-42'])).to include('Hello \1 {{2}}, your order A-42')
    end

    context 'with a body only' do
      let(:components) { [{ 'type' => 'BODY', 'text' => 'Hello {{1}}!' }] }

      it 'returns the body' do
        expect(template.render(['Jane'])).to eq('Hello Jane!')
      end
    end
  end

  describe '#sendable?' do
    it 'returns true' do
      expect(template).to be_sendable
    end

    context 'when the template is not approved' do
      let(:status) { 'PENDING' }

      it 'returns false' do
        expect(template).not_to be_sendable
      end
    end

    context 'when it is an authentication template' do
      let(:category) { 'AUTHENTICATION' }

      it 'returns false' do
        expect(template).not_to be_sendable
      end
    end

    context 'with a media header' do
      let(:components) do
        [{ 'type' => 'HEADER', 'format' => 'IMAGE' }, { 'type' => 'BODY', 'text' => 'Hello!' }]
      end

      it 'returns false' do
        expect(template).not_to be_sendable
      end
    end

    context 'with a header variable' do
      let(:components) do
        [{ 'type' => 'HEADER', 'format' => 'TEXT', 'text' => 'Order {{1}}' }, { 'type' => 'BODY', 'text' => 'Hello!' }]
      end

      it 'returns false' do
        expect(template).not_to be_sendable
      end
    end

    context 'with a named parameter' do
      let(:components) { [{ 'type' => 'BODY', 'text' => 'Hello {{first_name}}!' }] }

      it 'returns false' do
        expect(template).not_to be_sendable
      end
    end

    context 'with a button variable' do
      let(:components) do
        [
          { 'type' => 'BODY', 'text' => 'Hello!' },
          { 'type' => 'BUTTONS', 'buttons' => [{ 'type' => 'URL', 'text' => 'Track', 'url' => 'https://example.com/{{1}}' }] },
        ]
      end

      it 'returns false' do
        expect(template).not_to be_sendable
      end
    end

    context 'with a component which needs parameters of its own' do
      let(:components) do
        [{ 'type' => 'BODY', 'text' => 'Hello!' }, { 'type' => 'CAROUSEL', 'cards' => [] }]
      end

      it 'returns false' do
        expect(template).not_to be_sendable
      end
    end

    context 'with a static URL button' do
      let(:components) do
        [
          { 'type' => 'BODY', 'text' => 'Hello!' },
          { 'type' => 'BUTTONS', 'buttons' => [{ 'type' => 'URL', 'text' => 'Shop', 'url' => 'https://example.com' }] },
        ]
      end

      it 'returns true' do
        expect(template).to be_sendable
      end
    end
  end

  describe '#to_h' do
    it 'returns the data needed to offer the template' do
      expect(template.to_h).to eq(
        id:              '123',
        name:            'welcome',
        language:        'en',
        category:        'UTILITY',
        header:          'Example Corp',
        body:            'Hello {{1}}, your order {{2}} is ready. Thank you, {{1}}!',
        footer:          'Do not reply',
        buttons:         ['OK'],
        parameter_count: 2,
        sendable:        true,
      )
    end
  end

  describe '#attributes' do
    it 'allows to build the same template again' do
      expect(described_class.new(**template.attributes).to_h).to eq(template.to_h)
    end
  end
end
