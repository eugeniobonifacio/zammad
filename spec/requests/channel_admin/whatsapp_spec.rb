# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

require 'requests/channel_admin/base_examples'

RSpec.describe 'WhatsApp channel admin API endpoints', aggregate_failures: true, authenticated_as: :user, type: :request do
  let(:user) { create(:admin) }

  it_behaves_like 'base channel management', factory: :whatsapp_channel, path: :whatsapp

  describe 'POST /api/v1/channels_admin/whatsapp' do
    it 'creates a channel' do
      params = attributes_for(:whatsapp_channel)[:options]

      allow(Service::Channel::Whatsapp::Create).to receive(:execute).and_return(create(:whatsapp_channel))

      post '/api/v1/channels/admin/whatsapp', params: params

      expect(response).to have_http_status(:ok)
      expect(Service::Channel::Whatsapp::Create).to have_received(:execute)
    end
  end

  describe 'PUT /api/v1/channels_admin/whatsapp/ID' do
    let(:channel) { create(:whatsapp_channel) }

    it 'updates a channel' do
      params = attributes_for(:whatsapp_channel)[:options]

      allow(Service::Channel::Whatsapp::Update).to receive(:execute).and_return(channel)

      put "/api/v1/channels/admin/whatsapp/#{channel.id}", params: params

      expect(response).to have_http_status(:ok)
      expect(Service::Channel::Whatsapp::Update).to have_received(:execute)
      expect(json_response).to include(
        'options' => include(
          'access_token' => SensitiveParamsHelper::SENSITIVE_MASK
        )
      )
    end

    context 'with masked sensitive params' do
      it 'restores original sensitive values from the channel' do
        original_access_token = channel.options['access_token']
        original_app_secret   = channel.options['app_secret']

        allow(Service::Channel::Whatsapp::Update).to receive(:execute).and_return(channel)

        params = attributes_for(:whatsapp_channel)[:options].merge(
          access_token: SensitiveParamsHelper::SENSITIVE_MASK,
          app_secret:   SensitiveParamsHelper::SENSITIVE_MASK,
        )

        put "/api/v1/channels/admin/whatsapp/#{channel.id}", params: params

        expect(response).to have_http_status(:ok)
        expect(Service::Channel::Whatsapp::Update).to have_received(:execute).with(
          params:     include(
            'access_token' => original_access_token,
            'app_secret'   => original_app_secret,
          ),
          channel_id: channel.id.to_s,
        )
      end
    end
  end

  describe 'GET /api/v1/channels_admin/whatsapp/ID/templates' do
    let(:channel)   { create(:whatsapp_channel) }
    let(:templates) do
      [{ name: 'welcome', variants: [{ language: 'en', body: 'Hello {{1}}!' }], hidden: false, parameter_count: 1, parameters: [{ value: '', optional: false }] }]
    end

    before do
      allow(Service::Channel::Whatsapp::TemplateMapping::Show).to receive(:execute).and_return(templates)
    end

    it 'returns the templates with their parameter mapping' do
      get "/api/v1/channels/admin/whatsapp/#{channel.id}/templates"

      expect(response).to have_http_status(:ok)
      expect(json_response).to eq('templates' => templates.map(&:deep_stringify_keys))
      expect(Service::Channel::Whatsapp::TemplateMapping::Show).to have_received(:execute).with(channel:)
    end

    context 'when the user is an agent', authenticated_as: :agent do
      let(:agent) { create(:agent) }

      it 'denies access' do
        get "/api/v1/channels/admin/whatsapp/#{channel.id}/templates"

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe 'POST /api/v1/channels_admin/whatsapp/ID/templates' do
    let(:channel) { create(:whatsapp_channel) }
    let(:mapping) { { 'welcome' => [{ 'value' => 'Jane', 'optional' => true }] } }

    before do
      allow(Service::Channel::Whatsapp::TemplateMapping::Update).to receive(:execute).and_return(channel)
    end

    it 'stores the parameter mapping' do
      post "/api/v1/channels/admin/whatsapp/#{channel.id}/templates", params: { templates: %w[welcome thanks], template_parameters: mapping, hidden_templates: ['thanks'] }, as: :json

      expect(response).to have_http_status(:ok)
      expect(Service::Channel::Whatsapp::TemplateMapping::Update).to have_received(:execute)
        .with(channel:, names: %w[welcome thanks], mapping:, hidden: ['thanks'])
    end

    context 'when the user is an agent', authenticated_as: :agent do
      let(:agent) { create(:agent) }

      it 'denies access' do
        post "/api/v1/channels/admin/whatsapp/#{channel.id}/templates", params: { template_parameters: mapping }, as: :json

        expect(response).to have_http_status(:forbidden)
        expect(Service::Channel::Whatsapp::TemplateMapping::Update).not_to have_received(:execute)
      end
    end
  end

  describe 'POST /api/v1/channels_admin/whatsapp/preload' do
    it 'returns phone numbers to show in a form' do
      params = { business_id: '123', access_token: 'token' }
      output = {
        'phone_numbers' => [
          { 'name' => 'phone', 'value' => 123 }
        ]
      }

      allow(Service::Channel::Whatsapp::Preload).to receive(:execute).and_return(output)

      post '/api/v1/channels/admin/whatsapp/preload', params: params

      expect(response).to have_http_status(:ok)
      expect(json_response).to include('data' => output)
      expect(Service::Channel::Whatsapp::Preload).to have_received(:execute).with(**params)
    end

    context 'with masked access_token and channel_id' do
      let(:channel) { create(:whatsapp_channel) }
      let(:params)  { { business_id: channel.options['business_id'], access_token: SensitiveParamsHelper::SENSITIVE_MASK, channel_id: channel.id } }
      let(:output) do
        {
          'phone_numbers' => [
            { 'name' => 'phone', 'value' => 123 }
          ]
        }
      end

      it 'restores the real access_token from the channel' do
        allow(Service::Channel::Whatsapp::Preload).to receive(:execute).and_return(output)

        post '/api/v1/channels/admin/whatsapp/preload', params: params

        expect(response).to have_http_status(:ok)
        expect(Service::Channel::Whatsapp::Preload).to have_received(:execute).with(business_id: channel.options['business_id'].to_s, access_token: channel.options['access_token'])
      end
    end
  end
end
