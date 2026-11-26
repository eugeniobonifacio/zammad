# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class Service::Ticket::WhatsappTemplate::Base < Service::Base
  PHONE_NUMBER        = %r{\A\+\d{8,15}\z}
  UNRESOLVED_VARIABLE = %r{\#\{[^\}]*(?:no such (?:method|object)|not allowed)\}}

  attr_reader :ticket, :channel_id

  private

  # A ticket which already has a WhatsApp conversation is bound to its channel.
  #   Otherwise the requested channel is used, or the only active one.
  def channel
    return @channel if defined?(@channel)

    @channel = bound_channel ? channels.first : (requested_channel || only_channel)
  end

  def bound_channel
    return @bound_channel if defined?(@bound_channel)

    @bound_channel = Whatsapp::TicketChannel.find(ticket)
  end

  # The channels to choose from: only the one of the ticket if it is bound to it, and none if that is inactive.
  def channels
    @channels ||= if bound_channel
                    [bound_channel].select(&:active)
                  else
                    Channel.in_area(Whatsapp::TicketChannel::AREA).where(active: true).reorder(:id).to_a
                  end
  end

  def requested_channel
    return if channel_id.blank?

    channels.find { |elem| elem.id == channel_id.to_i }
  end

  def only_channel
    channels.first if channels.one?
  end

  # The templates of the channel, without the ones hidden from the agents.
  def templates
    @templates ||= channel ? Service::Channel::Whatsapp::Templates.execute(channel:).reject { |template| hidden_templates.include?(template.name) } : []
  end

  def hidden_templates
    @hidden_templates ||= Service::Channel::Whatsapp::TemplateMapping::Show.hidden(channel)
  end

  # The default values of the parameters of a template for this ticket. They come from
  #   the mapping of the channel, in which variables like `#{ticket.customer.firstname}`
  #   are replaced. Parameters without a usable value are left blank for the agent.
  #   The variables are restricted like in text modules: no settings or attributes
  #   which are not meant for agents.
  def default_parameters(template)
    Array.new(template.parameter_count) { |index| render_parameter(parameter_mapping(template)[index]&.dig(:value)) }
  end

  # Whether each parameter of a template may be left empty, as set in the mapping of the channel.
  def optional_parameters(template)
    Array.new(template.parameter_count) { |index| parameter_mapping(template)[index]&.dig(:optional) == true }
  end

  def parameter_mapping(template)
    @parameter_mapping ||= Service::Channel::Whatsapp::TemplateMapping::Show.mapping(channel)

    @parameter_mapping[template.name] || []
  end

  def render_parameter(value)
    return '' if value.blank?

    result = NotificationFactory::Renderer.new(
      objects:  { ticket:, user: current_user },
      locale:   current_user&.locale,
      template: value,
      escape:   false,
    ).render(debug_errors: true).strip

    # A value with a variable which is unknown, not allowed or without content for
    #   this ticket is not used at all, instead of sending an incomplete text.
    result.match?(UNRESOLVED_VARIABLE) ? '' : result
  rescue => e
    Rails.logger.error { "WhatsApp message template parameter '#{value}' could not be rendered: #{e.message}" }
    ''
  end

  # The recipient is the customer the ticket already talks to via WhatsApp,
  #   otherwise the customer of the ticket: by the mobile number, or by the
  #   WhatsApp user ID (BSUID) if no number is known.
  def recipient
    return @recipient if defined?(@recipient)

    @recipient = recipient_of_ticket || recipient_by_phone_number || recipient_by_user_id
  end

  def recipient_of_ticket
    from = ticket.preferences.dig(:whatsapp, :from)
    return if from.blank? || (from[:phone_number].blank? && from[:user_id].blank?)

    from.to_h.symbolize_keys.slice(:phone_number, :user_id, :username, :display_name).compact_blank
  end

  def recipient_by_phone_number
    phone_number = normalized_phone_number(customer&.mobile)
    return if phone_number.blank?

    { phone_number:, display_name: customer.fullname }
  end

  def recipient_by_user_id
    return if !customer

    authorization = Authorization.find_by(provider: Whatsapp::Webhook::Message::AUTHORIZATION_PROVIDER, user_id: customer.id)
    return if !authorization

    { user_id: authorization.uid, username: authorization.username, display_name: customer.fullname }.compact_blank
  end

  def customer
    @customer ||= ticket.customer
  end

  # Returns the digits of a phone number in international format, as the Cloud API
  #   expects them. Numbers without a country code are not guessed.
  def normalized_phone_number(number)
    number = number.to_s.gsub(%r{[\s().\-/]}, '').sub(%r{\A00}, '+')
    return if !number.match?(PHONE_NUMBER)

    number.delete('+')
  end

  def recipient_label
    return if recipient.blank?
    return "+#{recipient[:phone_number]}" if recipient[:phone_number].present?

    recipient[:username].presence || recipient[:user_id]
  end
end
