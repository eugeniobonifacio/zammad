# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

require 'rails_helper'

RSpec.describe 'Ticket WhatsApp message templates API endpoints', authenticated_as: :agent, type: :request do
  let(:ticket)      { create(:ticket) }
  let(:agent)       { create(:agent, groups: [ticket.group]) }
  let(:other_agent) { create(:agent) }
  let(:path)        { "/api/v1/tickets/#{ticket.id}/whatsapp_templates" }

  describe 'GET /api/v1/tickets/:ticket_id/whatsapp_templates' do
    let(:options) do
      { channels: [], channel_id: nil, recipient: nil, templates: [] }
    end

    before do
      allow(Service::Ticket::WhatsappTemplate::Options).to receive(:execute).and_return(options)
    end

    it 'returns the options of the ticket', :aggregate_failures do
      get path, params: { channel_id: 42 }, as: :json

      expect(response).to have_http_status(:ok)
      expect(json_response).to eq(options.stringify_keys)
      expect(Service::Ticket::WhatsappTemplate::Options).to have_received(:execute).with(ticket:, channel_id: 42)
    end

    it 'denies access without permission to the ticket', authenticated_as: :other_agent do
      get path, as: :json

      expect(response).to have_http_status(:forbidden)
    end

    it 'denies access to the customer of the ticket', authenticated_as: -> { ticket.customer } do
      get path, as: :json

      expect(response).to have_http_status(:forbidden)
    end

    it 'returns not found for an unknown ticket' do
      get '/api/v1/tickets/0/whatsapp_templates', as: :json

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'POST /api/v1/tickets/:ticket_id/whatsapp_templates' do
    let(:params)  { { template_name: 'welcome', language: 'en', parameters: ['Jane'], channel_id: 42 } }
    let(:article) { create(:ticket_article, ticket:) }

    before do
      allow(Service::Ticket::WhatsappTemplate::Send).to receive(:execute).and_return(article)
    end

    it 'sends the template and returns the article', :aggregate_failures do
      post path, params: params, as: :json

      expect(response).to have_http_status(:created)
      expect(json_response).to include('id' => article.id, 'ticket_id' => ticket.id)
      expect(Service::Ticket::WhatsappTemplate::Send).to have_received(:execute)
        .with(ticket:, template_name: 'welcome', language: 'en', parameters: ['Jane'], channel_id: 42)
    end

    it 'returns the error of the service', :aggregate_failures do
      allow(Service::Ticket::WhatsappTemplate::Send).to receive(:execute)
        .and_raise(Exceptions::UnprocessableContent, 'The WhatsApp message template is not available.')

      post path, params: params, as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(json_response).to include('error' => 'The WhatsApp message template is not available.')
    end

    it 'denies access without permission to the ticket', :aggregate_failures, authenticated_as: :other_agent do
      post path, params: params, as: :json

      expect(response).to have_http_status(:forbidden)
      expect(Service::Ticket::WhatsappTemplate::Send).not_to have_received(:execute)
    end
  end
end
