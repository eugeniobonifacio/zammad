# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# Sends a WhatsApp message template to the customer of a ticket, as an article of
#   the ticket. Templates can be sent at any time, so this starts a conversation
#   or resumes one whose 24 hour customer service window is closed.
class Service::Ticket::WhatsappTemplate::Send < Service::Ticket::WhatsappTemplate::Base
  attr_reader :template_name, :language, :parameters

  def initialize(ticket:, template_name:, language:, parameters: [], channel_id: nil)
    @ticket        = ticket
    @template_name = template_name
    @language      = language
    @parameters    = Array(parameters).map { |parameter| parameter.to_s.strip }
    @channel_id    = channel_id
  end

  def execute
    validate!

    ActiveRecord::Base.transaction do
      link_ticket
      create_article
    end
  end

  private

  def validate!
    raise Exceptions::UnprocessableContent, __('No WhatsApp channel is available for this ticket.') if !channel
    raise Exceptions::UnprocessableContent, __('The customer has neither a mobile number in international format nor a WhatsApp user ID.') if recipient.blank?
    raise Exceptions::UnprocessableContent, __('The WhatsApp message template is not available.') if !template&.sendable?

    return if parameters.size == template.parameter_count && missing_parameters.none?

    raise Exceptions::UnprocessableContent, __('The parameters of the WhatsApp message template are incomplete.')
  end

  # Blank parameters are only accepted where the mapping of the channel allows it.
  def missing_parameters
    optional = optional_parameters(template)

    parameters.each_index.select { |index| parameters[index].blank? && !optional[index] }
  end

  def template
    @template ||= templates.find { |elem| elem.name == template_name && elem.language == language }
  end

  # Remembers the channel and the recipient on the ticket, so that the message
  #   can be delivered and the reply of the customer is added to this ticket.
  #   The time of the template tells the agents that a reply is awaited.
  def link_ticket
    whatsapp = (ticket.preferences[:whatsapp] || {}).to_h.deep_symbolize_keys

    whatsapp[:channel_id]         = channel.id if ticket.preferences[:channel_id] != channel.id
    whatsapp[:from]               = recipient if whatsapp[:from].blank?
    whatsapp[:timestamp_template] = Time.zone.now.to_i.to_s

    ticket.preferences[:whatsapp] = whatsapp
    ticket.save!
  end

  def create_article
    Ticket::Article.create!(
      ticket_id:    ticket.id,
      type_id:      Ticket::Article::Type.lookup(name: 'whatsapp message').id,
      sender_id:    Ticket::Article::Sender.lookup(name: 'Agent').id,
      internal:     false,
      body:         template.render(parameters),
      content_type: 'text/plain',
      preferences:  {
        whatsapp: {
          template: {
            name:       template.name,
            language:   template.language,
            parameters:,
          },
        },
      },
    )
  end
end
