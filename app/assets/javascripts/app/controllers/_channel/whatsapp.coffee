class ChannelWhatsapp extends App.ControllerSubContent
  @requiredPermission: 'admin.channel_whatsapp'
  events:
    'click .js-new':     'new'
    'click .js-edit':    'edit'
    'click .js-templates': 'templates'
    'click .js-delete':  'delete'
    'click .js-disable': 'disable'
    'click .js-enable':  'enable'

  constructor: ->
    super

    @title __('WhatsApp'), true
    @load()

  load: =>
    @startLoading()
    @ajax(
      id: 'whatsapp_index'
      type: 'GET'
      url: "#{@apiPath}/channels/admin/whatsapp"
      processData: true
      success: (data) =>
        @stopLoading()
        App.Collection.loadAssets(data.assets)
        @render(data)
    )

  render: (data) =>
    channels = data.channel_ids.map (elem) -> App.Channel.find(elem)

    @html App.view('whatsapp/index')(
      channels: channels
    )

    new App.HttpLog(
      el: @$('.js-log')
      facility: 'WhatsApp::Business'
    )

  new: (e) =>
    e.preventDefault()

    new WhatsappAccountCloudAPIModal(
      container: @el.parents('.content')
      load: @load
      headPrefix: __('New')
    )

  edit: (e) =>
    e.preventDefault()

    id = $(e.target).closest('.action').data('id')
    channel = App.Channel.find(id)

    new WhatsappAccountCloudAPIModal(
      container: @el.parents('.content')
      channel: channel
      load: @load
      headPrefix: __('Edit')
    )

  templates: (e) =>
    e.preventDefault()

    id = $(e.target).closest('.action').data('id')

    new WhatsappTemplateMappingModal(
      container: @el.parents('.content')
      channel:   App.Channel.find(id)
    )

  delete: (e) =>
    e.preventDefault()
    id = $(e.target).closest('.action').data('id')

    new App.ControllerConfirm(
      message:     __('Are you sure?')
      buttonClass: 'btn--danger'
      callback: =>
        @ajax(
          id:   'whatsapp_delete'
          type: 'DELETE'
          url:  "#{@apiPath}/channels/admin/whatsapp/#{id}"
          processData: true
          success: =>
            @load()
        )
      container: @el.closest('.content')
    )

  disable: (e) =>
    e.preventDefault()

    id = $(e.target).closest('.action').data('id')

    @ajax(
      id:   'whatsapp_disable'
      type: 'POST'
      url:  "#{@apiPath}/channels/admin/whatsapp/#{id}/disable"
      processData: true
      success: =>
        @load()
    )

  enable: (e) =>
    e.preventDefault()

    id = $(e.target).closest('.action').data('id')

    @ajax(
      id:   'whatsapp_enable'
      type: 'POST'
      url:  "#{@apiPath}/channels/admin/whatsapp/#{id}/enable"
      processData: true
      success: =>
        @load()
    )

class WhatsappTemplateMappingModal extends App.ControllerModal
  head: __('WhatsApp message templates')
  shown: false
  buttonSubmit: __('Save')
  buttonCancel: true
  large: true

  constructor: ->
    super
    @fetch()

  url: =>
    "#{@apiPath}/channels/admin/whatsapp/#{@channel.id}/templates"

  fetch: =>
    @ajax(
      id:          "whatsapp_templates_#{@channel.id}"
      type:        'GET'
      url:         @url()
      processData: true
      success:     (data) =>
        @templates = data.templates
        @render()
      error:       (xhr) =>
        details    = xhr.responseJSON || {}
        @templates = []
        @error     = details.error_human || details.error || App.i18n.translatePlain('The message templates could not be loaded.')

        # Nothing was loaded, so there is nothing to save.
        @buttonSubmit = false
        @render()
    )

  content: =>
    for template in @templates
      template.language = @preferredLanguage(template.variants)

    $(App.view('whatsapp/template_mapping')(
      templates: @templates
      error:     @error
    ))

  events:
    'submit form':                        'submit'
    'click .js-submit:not(.is-disabled)': 'submit'
    'click .js-cancel':                   'cancel'
    'click .js-close':                    'cancel'
    'change .js-templateLanguage':        'languageChanged'

  # The values are edited in single line text fields which offer the variables after typing "::".
  post: =>
    @placeholder?.releaseController()
    @placeholder = undefined

    fields = @$('.js-templateParameter')
    return if !fields.length

    fields.ce(
      mode:      'textonly'
      multiline: false
    )

    @placeholder = new App.WidgetPlaceholder(
      el:       @$('.modal-body')
      selector: '.js-templateParameter'
      objects:  [
        {
          prefix:  'ticket'
          object:  'Ticket'
          display: __('Ticket')
        },
        {
          prefix:  'user'
          object:  'User'
          display: __('Current User')
        },
      ]
    )

  onClosed: =>
    @placeholder?.releaseController()

  # The text of a template is shown in the language of the admin, if it exists in it.
  preferredLanguage: (variants) ->
    locale    = (App.i18n.get() || '').toLowerCase()
    languages = _.map(variants, (variant) -> variant.language)

    _.find(languages, (language) -> language.toLowerCase().replace('_', '-') is locale) ||
      _.find(languages, (language) -> language.toLowerCase().split('_')[0] is locale.split('-')[0]) ||
      languages[0]

  languageChanged: (e) ->
    select = $(e.currentTarget)

    select.closest('.js-template').find('.js-templateBody').each (index, body) ->
      $(body).toggleClass('hide', $(body).data('language') isnt select.val())

  # One list of parameters per template name, in the order of the parameters.
  mapping: =>
    result = {}

    @$('.js-templateParameter').each (index, input) =>
      name     = $(input).data('template')
      position = parseInt($(input).data('index'), 10)
      optional = @$(".js-templateParameterOptional[data-template=\"#{name}\"][data-index=\"#{position}\"]")

      result[name] ||= []
      result[name][position] =
        value:    $(input).text().trim()
        optional: optional.prop('checked') is true

    result

  hiddenTemplates: =>
    _.map(@$('.js-templateHidden:checked'), (input) -> $(input).data('template'))

  onSubmit: (e) =>
    return if @error or _.isEmpty(@templates)

    @clearAlerts()
    @formDisable(e)

    @ajax(
      id:          "whatsapp_templates_update_#{@channel.id}"
      type:        'POST'
      url:         @url()
      data:        JSON.stringify(
        templates:           _.map(@templates, (template) -> template.name)
        template_parameters: @mapping()
        hidden_templates:    @hiddenTemplates()
      )
      processData: true
      success:     =>
        # The changes are saved, closing must not ask to discard them.
        @initalFormParamsIgnore = true
        @close()
      error:       (xhr) =>
        @formEnable(e)
        details = xhr.responseJSON || {}
        @showAlert(details.error_human || details.error || App.i18n.translatePlain('The message templates could not be saved.'))
    )

class WhatsappAccountCloudAPIModal extends App.ControllerModal
  head: __('WhatsApp Account')
  shown: true
  buttonSubmit: __('Next')
  buttonClass: 'btn--primary'
  buttonCancel: true
  small: true

  content: =>
    $(App.view('whatsapp/account_cloud_api')(
      channel: @channel
      params:  @params
    ))

  onSubmit: (e) =>
    element = $(e.target).closest('form').get(0)
    if element && element.reportValidity && !element.reportValidity()
      return false

    @clearAlerts()
    @formDisable(e)

    params = if @params then _.extend(@params, @formParams()) else @formParams()

    if @channel
      params.channel_id = @channel.id

    @ajax(
      id: 'whatsapp_initial'
      type: 'POST'
      url: "#{@apiPath}/channels/admin/whatsapp/preload"
      data: JSON.stringify(params)
      processData: true
      success: (data) =>
        @el.removeClass('fade')
        @close()

        params.available_phone_numbers = data.data.phone_numbers

        new WhatsappAccountPhoneNumberModal(
          params:     params
          channel:    @channel
          container:  @container
          load:       @load
          headPrefix: @headPrefix
        )
      error: (xhr) =>
        data = JSON.parse(xhr.responseText)
        @formEnable(e)
        error_message = App.i18n.translateContent(data.error || __('The WhatsApp connection could not be saved.'))
        @showAlert(error_message)
    )

class WhatsappAccountPhoneNumberModal extends App.ControllerModal
  head: __('WhatsApp Account')
  shown: true
  buttonCancel: true
  small: true

  content: =>
    reminder_active = if _.isUndefined(@channel?.options?.reminder_active) then true else @channel.options.reminder_active

    content = $(App.view('whatsapp/account_phone_number')(
      channel:         @channel
      params:          @params
      reminder_active: reminder_active
    ))

    preselected_group_id = if @channel then @channel.group_id else 1

    content.find('.js-reminderActive').replaceWith App.UiElement.switch.render(
      name: 'reminder_active'
      null: false
      default: true
      display: __('Automatic reminders')
      value: reminder_active
    )

    content.find('.js-switch input[name="reminder_active"]')
      .off('change.reminder')
      .on('change.reminder', (e) ->
        $('.js-reminderMessage').toggle(e.target.checked)
      )

    content.find('.js-messagesGroup').replaceWith App.UiElement.tree_select.render(
      name: 'group_id'
      multiple: false
      limit: 100
      null: false
      relation: 'Group'
      nulloption: true
      value: preselected_group_id
    )

    content.find('.js-phoneNumbers').replaceWith App.UiElement.select.render(
      name: 'phone_number_id'
      multiple: false
      value: @channel?.options?.phone_number_id || @params.available_phone_numbers?[0]?.value
      options: @params.available_phone_numbers?.map (elem) -> { name: elem.label, value: elem.value }
      rejectNonExistentValues: true
    )

    content

  onClosed: =>
    return if !@isChanged
    @isChanged = false
    @load()

  onSubmit: (e) =>
    element = $(e.target).closest('form').get(0)
    if element && element.reportValidity && !element.reportValidity()
      return false

    @clearAlerts()

    if @channel
      url    =  "#{@apiPath}/channels/admin/whatsapp/#{@channel.id}"
      method = 'PUT'
    else
      url    = "#{@apiPath}/channels/admin/whatsapp"
      method = 'POST'

    @formDisable(e)

    params = @formParams()

    @ajax(
      id: 'whatsapp_save'
      type: method
      url: url
      data: JSON.stringify(params)
      processData: true
      success: (data) =>
        @isChanged = true
        @el.removeClass('fade')
        @close()

        new WhatsappAccountWebhookModal(
          channel:    data
          container:  @container
          headPrefix: @headPrefix
        )
      error: (xhr) =>
        data = JSON.parse(xhr.responseText)
        @formEnable(e)
        error_message = App.i18n.translateContent(data.error || __('The WhatsApp connection could not be saved.'))
        @showAlert(error_message)
    )

class WhatsappAccountWebhookModal extends App.ControllerModal
  head: __('WhatsApp Account')
  shown: true
  buttonSubmit: __('Finish')
  buttonClass: 'btn--primary'
  small: true
  events:
    'click .js-copy':   'copyInputToClipboard'
    'click .js-select': 'selectAll'

  content: =>
    $(App.view('whatsapp/account_webhook')(
      channel: @channel
      callback_url: "#{@Config.get('http_type')}://#{@Config.get('fqdn')}/#{@apiPath}/channels_whatsapp_webhook/#{@channel.options?.callback_url_uuid}"
    ))

  onSubmit: (e) =>
    @close()

App.Config.set('Whatsapp', {
  prio: 5600,
  name: __('WhatsApp'),
  parent: '#channels',
  target: '#channels/whatsapp',
  controller: ChannelWhatsapp,
  permission: ['admin.channel_whatsapp']
}, 'NavBarAdmin')
