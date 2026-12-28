# rubilling
A Rails Billing Service

## Goals

Create a simple but powerful Ruby on Rails billing service that is interacted with through JSON APIs to be able to handle virtually any billing situation.

Data models and API calls should all provide monitorable and validatable data sources to (ideally) ensure that errors are not happening and (if they do happen) as much data as possible to quickly identify and solve bugs.

Avoid complicated design patterns to increase readability and understandability while following (largely) standard Ruby on Rails conventions:
- All code must be reviewable by humans, reviewed by humans before a pull request is created, and requires human approval to merge
    - This is not inteded to be a knee-jerk "AI IS BAD" opinion. This codebase is intended to be written by, understandable to, and debuggble by humans.
    - Any commits with Claude (or other AI agents) as co-authors will be rejected, humans should be using git to validate that only intended code is being committed and put up for review
- Service classes for re-useable and composable units of business logic called by Controllers and Jobs to perform actions
    - Author's note: IMO, this is a missing concept in base Rails that would decrease complexity of Rails apps
- Sidekiq for asynchronous processing (?)
    - Author's note: for simplicity, it's probably worth looking into the newer Rails async processing paradigms, but Sidekiq has been rock solid
- No engines
    - Author's note: as cool as engines have the potential to be, they end up having all of the downsides of monoliths with all of the downsides of microservices. In addition, the scope of rubilling's invoicing app shouldn't require engines to manage separation of concerns and complexity.
- Rspec for tests
    - Author's note: I like Rspec
- Don't use `attr_accessor` over `@` unless you need to access class values from outside of that class
    - Author's note: `@` is clear that it's an instance variable instead of a local variable or method

## Data Structures

### Invoices
Analogous to the bill you receive at a restaraunt. An Invoice will have at least one Line Item, each of which will have at least one Adjustment.

If the total value of all Adjustments `amount_in_cents` of an Invoice sum up to zero, the invoice is considered paid. If the total value of all Adjustments are positive, the paying Entity owes money on the Invoice. If the total value of all Adjustments is negative, the paying Entity is owed money (this should not happen in normal circumstances).

### Line Items
Analogous to an individual dish or drink on the bill you receive at a restaraunt. The details of price, taxes, promotions, and discounts will be enumerated in the Line Item's Adjustments.

The value of a Line Item can be calculated similarly to the

The `amount_in_cents` of the Line Item's `BASE_PRICE` Adjustment is determined by its Variant's `amount_in_cents` multiplied by the Line Item's Quantity.

### Adjustments
A breakdown of the billing parts of each individual Line Item on an Invoice. These aren't usually seen by a customer on a restaurant bill, but are there to help calculate the values on the bill.

If an Adjustment's `amount_in_cents` is positive, then it is an Adjustment that represents a value owed by the paying Entity (base cost, taxes, etc.). If the Adjustemnt's `amount_in_cents` is negative, it's a value that represents a reduction in the value owed by the paying Entity (a payment, discount, credit, etc.).

For display to the customer, Adjustments may be displayed separately from the Line Item that they belong to. For example, a single Tax value is usually displayed for the whole Invoice even though the Tax Adjustments apply to and belong to individual Line Items.

### Transactions
Charges on the bill you receive at a restaraunt.

This is an internal representation of a payment received from a Payor Entity (the Entity paying the Invoice) to a payee Entity (the Entity receiving the money).

A transaction may be for an amount larger or smaller than the value of any individual invoice, and thus require Applied Transactions to link Payment Adjustments to the Transactions that they originate from. If a Transaction does not cover the full value of an Invoice, the Invoice is considered partially paid.

Transactions that are larger than the value of any individual Invoice requires a payment waterfall to determine the priority (and there fore order) in which the Transaction is applied to unpaid or partially paid Invoices that belong to the Payor Entity.

### Applied Transactions
There is no analogous part of a restaurant bill.

The link between a Transaction and an Invoice that lets you partially pay an Invoice, or (potentialy) pay multiple Invoices with a single Transaction.

If an invoice has been paid (partially or fully), it will have at least one Applied Transaction with a link to the Transaction representation of the payment.

Applied Transactions are functionally a join table between Invoices and Transactions.

### Entity
You, a customer of your business, or a vendor that you need to pay.

A Payor Entity is the party that owes money on an invoice. This is usually a customer, but can be your company if it's an invoice for services rendered by another party.

A Payee Entity is the party that is owed money on an invoice. This is usually your company, but can be another party if it's an invoice for services rendered by that party.

Entity 1 should be you (your company) who is receiving money from customers or paying out to vendors.

### Product
Analogous to a menu item at the restaurant, like Pizza or Spaghetti.

Each Product must have a Variant that stores the price used to calculate Line Item Base Adjustment values.

### Variant
Analogous to a menu item that has a variety of types that can be ordered, like a Cheese Pizza, a Pepperoni Pizza, and a Mushroom Pizza.

The individual type of product that is billed for. The variant has the base value (`amount_in_cents`) that gets multiplied by the Line Item's quantity to determine the Base Cost Adjustment for a Line Item.

### Payment Method
What you use to pay the restaurant bill at the end of your meal.

The method an Entity uses to pay an Invoice. This is a reference to a payment system's actual payment method and is not directly chargeable as such.

### Promotion
A promo code that will discount the value of your restaurant bill in some manner.

A representation of a promo code that can be applied to Invoices. Promotions with a Variant can only be applied to Invoices that have a Line Item with that Variant. A Promotion that does not have a Variant can be applied to any Invoice.

Promotions store the value of the discount (either a flat `amount_in_cents` or a percentage amount).

### Applied Promotion
Similarly to an Applied Transaction, there is no direct representation of this concept on a restaurant bill, but functions to link values under the hood.

Applied Promotions track the application of a Promotion to an Invoice (and Line Item) with the actual `amount_in_cents` calculated as applied. This model is directly analogous to an Applied Transaction, but for a Promotion.

### Log
Logs are not directly a billing object, but there should be a Log for each action (API call received, asynchronous job called, Service class called, etc.) performed by rubilling to be able to view a history of each call to allow us to validate that each call is performed properly and identify when and where issues occurred.

Please note that these logs are not intended to replace monitoring calls like Datadog or other services, but are designed to provide direct links to models as necessary, store API call parameters, and (potentially) provide a queryable call stack all to aid debugging by reconstructing calls and provide another validation source.

Every call to an API endpoint, Service class, or other unit of logic should create a Log object with a reference to the parent Log (if applicable, calls to API endpoints and periodic asynchronous jobs will likely not have this), the name of the class that is currently being called, parameters, and a status field that gets updated as desired.
