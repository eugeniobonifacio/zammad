class App.TicketWhatsappTemplate extends App.ControllerModal
  buttonClose: true
  buttonCancel: true
  buttonSubmit: __('Send')
  head: __('WhatsApp message template')
  shown: false

  events:
    'submit form':                        'submit'
    'click .js-submit:not(.is-disabled)': 'submit'
    'click .js-cancel':                   'cancel'
    'click .js-close':                    'cancel'
    'change [name="channel_id"]':         'channelChanged'
    'change [name="language"]':           'languageChanged'
    'change [name="template"]':           'templateChanged'
    'input .js-parameter':                'renderPreview'

  constructor: ->
    super
    @fetch()

  url: =>
    "#{@apiPath}/tickets/#{@ticket.id}/whatsapp_templates"

  fetch: (channelId) =>
    params = {}
    params.channel_id = channelId if channelId

    @ajax(
      id:          "ticket_whatsapp_templates_#{@ticket.id}"
      type:        'GET'
      url:         @url()
      data:        params
      processData: true
      success:     (data) =>
        @options = data

        if @initRenderingDone
          @update()
        else
          @render()
      error:       (xhr) =>
        details = xhr.responseJSON || {}
        message = details.error_human || details.error || App.i18n.translatePlain('The message templates could not be loaded.')

        # Without the options there is nothing to choose from, only the reason is shown.
        @options = { channels: [], templates: [], error: message }

        if @initRenderingDone
          @update()
        else
          @render()
    )

  content: =>
    $(App.view('ticket_zoom/whatsapp_template_modal')(
      channels:  @options.channels
      channelId: @options.channel_id
      recipient: @options.recipient
      templates: @options.templates
      languages: @languages()
      language:  @options.language
      error:     @options.error
    ))

  post: =>
    @renderTemplates()

  languages: =>
    _.uniq(_.map(@options.templates, (template) -> template.language)).sort()

  languageChanged: =>
    @clearAlerts()
    @renderTemplates()

  # The templates of the selected language. A template which exists in the new
  #   language too stays selected, together with the values already filled in.
  renderTemplates: =>
    select   = @$('[name="template"]')
    language = @$('[name="language"]').val()
    previous = @selectedTemplate()
    values   = @parameters()

    select.empty()

    for template, index in @options.templates
      continue if template.language isnt language

      option = $('<option>').val(index).text(template.name)
      option.prop('selected', true) if previous and template.name is previous.name
      select.append(option)

    keepValues = previous and @selectedTemplate()?.name is previous.name

    @renderParameters(if keepValues then values)

  channelChanged: (e) =>
    @fetch($(e.currentTarget).val())

  templateChanged: =>
    @clearAlerts()
    @renderParameters()

  selectedTemplate: =>
    @options.templates[parseInt(@$('[name="template"]').val(), 10)]

  # One input per parameter of the template, a repeated placeholder is asked for once.
  renderParameters: (values) =>
    template = @selectedTemplate()
    count    = template?.parameter_count || 0

    indexes  = if count > 0 then [1..count] else []

    # The values come from the mapping of the channel and can be changed before sending.
    @$('.js-parameters').html(App.view('ticket_zoom/whatsapp_template_parameters')(
      parameters: indexes
      values:     values || template?.parameters || []
      optional:   template?.optional_parameters || []
    ))

    @renderPreview()

  parameters: =>
    _.map(@$('.js-parameter'), (input) -> $(input).val().trim())

  # The message as the customer receives it, placeholders stay visible until they are filled in.
  renderPreview: =>
    template = @selectedTemplate()

    if !template
      @$('.js-preview').text('')
      return

    parameters = @parameters()
    optional   = template.optional_parameters || []
    body       = template.body.replace(/\{\{\s*(\d+)\s*\}\}/g, (placeholder, index) ->
      position = parseInt(index, 10) - 1

      # A parameter which may be left empty disappears from the message.
      return parameters[position] if parameters[position] or optional[position]

      placeholder
    )

    @$('.js-preview').text(_.compact([template.header, body, template.footer]).join('\n\n'))
    @$('.js-buttons').text(template.buttons.join(' · ')).toggleClass('hide', _.isEmpty(template.buttons))

  onSubmit: (e) =>
    template = @selectedTemplate()

    if !template
      @showAlert(App.i18n.translatePlain('Please select a message template.'))
      return

    parameters = @parameters()

    optional = template.optional_parameters || []

    if _.some(parameters, (parameter, index) -> _.isEmpty(parameter) and !optional[index])
      @showAlert(App.i18n.translatePlain('Please fill in all parameters of the message template.'))
      return

    @clearAlerts()
    @formDisable(e)

    @ajax(
      id:          "ticket_whatsapp_template_send_#{@ticket.id}"
      type:        'POST'
      url:         @url()
      data:        JSON.stringify(
        template_name: template.name
        language:      template.language
        parameters:    parameters
        channel_id:    @options.channel_id
      )
      processData: true
      success:     =>
        @close()
      error:       (xhr) =>
        @formEnable(e)
        details = xhr.responseJSON || {}
        @showAlert(details.error_human || details.error || App.i18n.translatePlain('The message could not be sent.'))
    )
