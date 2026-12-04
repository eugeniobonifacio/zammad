# Zammad 7.3 with WhatsApp improvements

This branch is Zammad 7.3.1 (`stable`) plus a set of improvements to the WhatsApp Business
channel. It exists so that the changes can be tried together on a stable release while they
are being proposed to Zammad one by one.

It is not an official Zammad release and is not supported by Zammad GmbH.

## What it adds

**Customers without a phone number.** WhatsApp no longer sends a phone number for users who
enabled a username; the webhook carries a business-scoped user ID (BSUID) instead. Stock
Zammad puts all such users under one broken customer (mobile `+`) and cannot reply to them.
With this branch:

- each of these users becomes a customer of their own, identified by the BSUID;
- agents can reply to them, and reminders and the notice for unsupported message types
  reach them;
- a phone number shared later is added to the existing customer.

Based on [zammad/zammad#6435](https://github.com/zammad/zammad/pull/6435) by `blackzafiqz`,
with fixes proposed in [blackzafiqz/zammad#1](https://github.com/blackzafiqz/zammad/pull/1).

**More incoming message types.** These are shown as ticket articles instead of being
rejected as unsupported:

- button messages, the quick replies to a message template;
- replies to interactive messages (`button_reply` and `list_reply`);
- the ad or post a message came from (referral), for every message type.

**Message templates.** Agents can start a conversation, or resume one after the 24-hour
customer service window has closed, by sending an approved message template from the
ticket:

- from the ticket menu, or directly from the alert about the closed window;
- to the customer of any ticket, also one that did not start on WhatsApp;
- with default values per template parameter and the option to hide templates from agents,
  both set in the channel settings.

Italian translations for the new strings are included in `i18n/whatsapp.it-it.po`.

## Limitations

- Message templates are available in the classic (CoffeeScript) interface only, and only
  templates with text parameters in the body are supported.
- For interactive message types other than `button_reply` and `list_reply`, for example
  flows, the article shows only the type name.
- A username is not a valid recipient and cannot be converted into a BSUID: a customer who
  only gave a username has to write first. This is a restriction of the WhatsApp Cloud API.
- Sending to a customer without a phone number is covered by automated tests only. It has
  not been tried against the live WhatsApp API yet.

## Trying it

Use this branch in place of Zammad's `stable` branch in a
[source installation](https://docs.zammad.org/en/latest/install/source.html), or build a
container image from it.

- No database migrations are added. Switching between this branch and stock Zammad 7.3.1
  needs no migration in either direction.
- Data written by these features (customers identified by a BSUID, template settings of a
  channel) stays in the database and is ignored by stock Zammad.

## How this branch is maintained

- It is rebuilt on top of `stable` whenever Zammad publishes a patch release, and then
  **force-pushed**. Do not base long-lived work on it.
- Each change is developed for Zammad's `develop` branch in a branch of its own, which is
  where pull requests come from.

Feedback and test results are welcome as comments on the pull requests above.
