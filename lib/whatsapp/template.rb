# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

# A message template of a WhatsApp business account, as returned by the Cloud API.
#   Templates are the only way to message a customer outside of the 24 hour
#   customer service window, e.g. to start a conversation.
class Whatsapp::Template
  PLACEHOLDER          = %r{\{\{\s*(\d+)\s*\}\}}
  STATUS_APPROVED      = 'APPROVED'.freeze
  SUPPORTED_COMPONENTS = %w[HEADER BODY FOOTER BUTTONS].freeze
  SUPPORTED_BUTTONS    = %w[QUICK_REPLY PHONE_NUMBER URL].freeze
  UNSUPPORTED_CATEGORY = 'AUTHENTICATION'.freeze

  attr_reader :id, :name, :language, :category, :status, :components

  def initialize(name:, language:, id: nil, category: nil, status: nil, components: [])
    @id         = id
    @name       = name
    @language   = language
    @category   = category
    @status     = status
    @components = Array(components).map { |component| component.to_h.deep_symbolize_keys }
  end

  # Plain attributes, suitable for caching and for building the template again.
  def attributes
    { id:, name:, language:, category:, status:, components: }
  end

  def approved?
    status == STATUS_APPROVED
  end

  def header_text
    header = component('HEADER')

    header[:text] if header && header[:format] == 'TEXT'
  end

  def body_text
    component('BODY')&.dig(:text).to_s
  end

  def footer_text
    component('FOOTER')&.dig(:text)
  end

  def buttons
    Array(component('BUTTONS')&.dig(:buttons))
  end

  # The number of parameters is the highest placeholder index, a repeated `{{1}}` counts once.
  def parameter_count
    body_text.scan(PLACEHOLDER).flatten.map(&:to_i).max || 0
  end

  # Only the positional text placeholders of the body can be filled in. Templates
  #   which need anything else (media headers, header or button variables, named
  #   parameters, one-time passwords, carousels) can not be sent.
  def sendable?
    approved? && body_text.present? && category != UNSUPPORTED_CATEGORY && !unsupported_components? && !unsupported_variables?
  end

  # The message text as the customer receives it.
  def render(parameters = [])
    [header_text, render_body(parameters), footer_text].compact_blank.join("\n\n")
  end

  def to_h
    {
      id:,
      name:,
      language:,
      category:,
      header:          header_text,
      body:            body_text,
      footer:          footer_text,
      buttons:         buttons.pluck(:text),
      parameter_count:,
      sendable:        sendable?,
    }
  end

  private

  def component(type)
    components.find { |elem| elem[:type].to_s.casecmp?(type) }
  end

  def render_body(parameters)
    body_text.gsub(PLACEHOLDER) { parameters[Regexp.last_match(1).to_i - 1].to_s }
  end

  def unsupported_components?
    components.any? { |elem| SUPPORTED_COMPONENTS.exclude?(elem[:type].to_s.upcase) }
  end

  def unsupported_variables?
    header = component('HEADER')

    return true if header && (header[:format] != 'TEXT' || variable?(header[:text]))
    return true if variable?(body_text.gsub(PLACEHOLDER, ''))

    buttons.any? { |button| SUPPORTED_BUTTONS.exclude?(button[:type]) || variable?(button[:url]) }
  end

  def variable?(text)
    text.to_s.include?('{{')
  end
end
