class App.TicketZoomChannel

  constructor: (ticket) ->
    @ticket = ticket

  channelAlert: =>
    # Add a frontend module layer here for other channels, if the need arises.
    @whatsappAlert() if _.has(@ticket.preferences, 'whatsapp')

  whatsappAlert: =>
    lastWhatsappTimestamp = @ticket.preferences.whatsapp.timestamp_incoming
    lastTemplateTimestamp = @ticket.preferences.whatsapp.timestamp_template

    # In case the ticket is closed, hide the alert.
    return null if /^(closed|merged|removed)$/.test(@ticket.state.name)

    # Determine the end of the customer service window and set the appropriate alert text and type.
    timeWindowEnd = new Date(lastWhatsappTimestamp * 1000 + 24 * 60 * 60 * 1000) if lastWhatsappTimestamp

    # If no time window is open, but a message template was sent since the last message
    #   of the customer, return an info alert: the window opens with the reply of the customer.
    if (not timeWindowEnd or timeWindowEnd <= new Date()) and lastTemplateTimestamp and (not lastWhatsappTimestamp or parseInt(lastTemplateTimestamp, 10) > parseInt(lastWhatsappTimestamp, 10))
      return {
        text: __('A WhatsApp message template was sent %s. Further WhatsApp messages can be sent as soon as the customer replies.')
        textPlaceholder: App.ViewHelpers.humanTime(new Date(lastTemplateTimestamp * 1000))
        noQuote: true
        type: 'info'
        awaitingReply: true
      }

    # In case the customer service window is not open yet, hide the alert.
    return null if not timeWindowEnd

    # If time window is already closed, return an error alert.
    if timeWindowEnd <= new Date()
      return {
        text: __('The 24 hour customer service window is now closed, no further WhatsApp messages can be sent.')
        type: 'danger'
        # The window opens again with the reply of the customer to a message template.
        action:
          name:  'whatsapp-template'
          label: __('Send message template')
      }

    # Otherwise, return a warning alert with a "humanized" end time of the window.
    return {
      text: __('You have a 24 hour window to send WhatsApp messages in this conversation. The customer service window closes %s.')
      textPlaceholder: App.ViewHelpers.humanTime(timeWindowEnd)
      noQuote: true
      type: 'warning'
    }
