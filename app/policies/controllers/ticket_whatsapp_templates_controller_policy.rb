# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class Controllers::TicketWhatsappTemplatesControllerPolicy < Controllers::ApplicationControllerPolicy
  def index?
    access?
  end

  def create?
    access?
  end

  private

  def access?
    ticket = Ticket.find(record.params[:ticket_id])

    TicketPolicy.new(user, ticket).agent_update_access?
  end
end
