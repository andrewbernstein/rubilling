# Invoices
## Create Invoices
- Create a blank invoice (no line items)
- Create an invoice with line items by providing entities and associated quantities

## Invalidate Invoices
- Validate that the invoice is in an invalidateable state
  - Fail to invalidate an invoice that has already been paid if refund is not desired
  - Fail to invalidate an invoice that is outside the refundable window
    - Is this window data-driven? Is this window determined by payment provider?
  - Are there other states where we would want to prevent the inv
- Invalidate an invoice that has not been paid
- Invalidate and refund an invoice that has been paid

## Charge Invoices
- Validate invoice is in a chargeable state
- Mark invoice as charge in progress
- Mark invoice as partially paid
  - Invoice can be charged again in this state
- Mark invoice as charged
  - Only after Transaction(s) and Applied Transaction(s) have been successfully applied

# Line Items

## Create Line Items
- Create a line item from a variant and a quantity
- Create multiple line items from variants and associated quantities

## Delete Line Items
- Delete a line item, deleting associated adjustments first

## Update Line Items
- Change the quantity of a line item, deleting and recreating adjustments afterwards
  - This should not be done after the invoice is marked as charged

# Adjustments

## Create Adjustments
- Validate that the invoice is in a modifiable state before creating adjustments
  - Do not modify base adjustments after charge
- Create all adjustment types with the correct positive or negative values
- Create offsetting credit adjustments when refunding a Transaction

## Delete Adjustments
- Delete adjustments before deletion of the associated line item
- Delete adjustments for the un-application of a payment
  - Should there be an option to add adjustments that reverse the payment instead of deleting adjustments?
- Delete adjustments for the un-application of a promotion
  - Should there be an option to add adjustments that reverse the promotion instead of deleting adjustments?

## Recreate Adjustments
- Delete and recreate adjustments for a line item through using the line item's variant, applied transactions, and applied promotions
  - this is mostly for if there's an error and data needs to be reconstructed

# Transactions
- Create transactions when reported by payment processors
- Do not allow updating transactions
- Allow linking a transaction to a matching refund (partial or full) for the transaction

# Applied Transactions
- After a Transaction is reported from a payment processor, create an Applied Transaction for the relevant invoice
- Partial payments and a payments waterfall are not planned at the moment
- Partial refunds should be possible

# Entities
- Create an entity
- Update an entity
- Invalidate an entity

# Products
- Create a product
- Invalidate a product, also invalidating all of its variants

# Variants
## Fixed price variants
e.g. T-shirts alway costs $20

## Variable cost variants
### Potential use cases
- a cruse room costs $400 a night if booked early, $500 if booked late
  - Should this be represented as discounts depending on when you book?
- Alice charges $30 an hour, Bob charges $25 an hour for the same service
  - Could be represented as separate variants for Alice and Bob, but that would likely get unwieldy with large numbers of people/services supplied

# Payment Methods

# Promotions

# Applied Promotions

# Taxes
- Do we need an applied taxes model for recreating adjustments?
- Currently, taxes are just a representative pass-through of data
  - Integration wtih tax services will have to be covered in the future

# Balances/Credits
- No balances or credits should be created at this time

# Logs

# Misc notes
How to represent shipping costs? Does it get represented as an adjustment on each line due to the varying size/weight of each product or as a separate variable-cost fee on the invoice?

# Examples
## Cruise Line
### Assumptions
Base room cost is $800, displayed as split amongst the first two adults in a room
- Should there be additional supplementary cost adjustments to represent this?
- This may just be a future issue for an future ERP integration features
Food per adult is $400
Taxes and feees per adult is $200

### 1 Adult one standard room
Costs the same as 2 adults one room
Adult 1: $1600 (I think?)
Taxes and fees: $200

### 2 Adults one standard room
Displayed breakdown:
Adult 1: $800
Adult 2: $800
Taxes and Fees: $400

### 4 Adults one standard room
Displayed breakdown:
Adult 1: $800
Adult 2: $800
Adult 3: $400
Adult 4: $400
Taxes and fees: $800
What does this look like under the hood?
