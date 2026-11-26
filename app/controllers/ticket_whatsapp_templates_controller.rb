# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class TicketWhatsappTemplatesController < ApplicationController
  prepend_before_action :authenticate_and_authorize!

  def index
    render json: Service::Ticket::WhatsappTemplate::Options.execute(
      ticket:,
      channel_id: params[:channel_id],
    )
  end

  def create
    article = Service::Ticket::WhatsappTemplate::Send.execute(
      ticket:,
      template_name: params[:template_name],
      language:      params[:language],
      parameters:    params[:parameters],
      channel_id:    params[:channel_id],
    )

    render json: article.attributes_with_association_names, status: :created
  end

  private

  def ticket
    @ticket ||= Ticket.find(params[:ticket_id])
  end
end
