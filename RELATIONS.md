# Data Structures

## Invoices
- An Invoice HAS MANY Line Items
- An Invoice HAS MANY Adjustments THROUGH Line Items
- An Invoice HAS MANY Transactions
    - Author's note: most Invoices will only have one Transaction, even if you allow partial payments of Invoices
- An Invoice HAS MANY Payor Entities
    - In the Restaraunt analogy, this is the Customer
- An Invoice HAS MANY Payee Entities
    - In the Restaraunt analogy, this is the Restaraunt
- An Invoice HAS MANY Applied Promotions

## Line Items
- A Line Item BELONGS TO an Invoice
- A Line Item HAS MANY Adjustments
- A Line Item HAS ONE Variant
- A Line Item HAS MANY Applied Promotions

## Adjustments
- An Adjustment BELONGS TO an Invoice
- An Adjustment BELONGS TO a Line Item
- An Adjustment BELONGS TO a Variant THROUGH Line Items
- An Adjustment BELONGS TO an Applied Transaction
- An Adjustment BELONGS TO a Trasaction THROUGH an Applied Transaction
- An Adjustment HAS MANY Applied Promotions
- An Adjustment HAS MANY Promotions THROUGH Applied Promotions

## Transactions
- A Transaction HAS MANY Applied Transactions
- A Transaction HAS MANY Invoices THROUGH Applied Transactions
- A Transaction HAS MANY Adjustments THROUGH Applied Transactions
- A Transaction HAS ONE Payor Entity THROUGH Payment Methods
- A Transaction HAS ONE Payee Entity
- A Transaction HAS ONE Payment Method

## Applied Transactions
This is functionally a join table between Invoices and Transactions.

- An Applied Transaction BELONGS TO an Invoice
- An Applied Transaction BELONGS TO a Transaction
- An Applied Transaction BELONGS TO a Payment Method THROUGH its Transaction

## Entity
- An Entity HAS MANY Invoices
- An Entity HAS MANY Payor Transactions THROUGH Transactions
- An Entity HAS MANY Payee Transactions
- An Entity HAS MANY Payment Methods

## Product
- A Product HAS MANY Variants

## Variant
- A Variant BELONGS TO a Product

## Payment Method
- A Payment Method BELONGS TO an Entity
- A Payment Method HAS MANY Transactions

## Promotion
- A Promotion HAS MANY Applied Promotions
- A Promotion HAS ONE Variant

## Applied Promotion
- An Applied Promotion BELONGS TO a Promotion
- An Applied Promotion BELONGS TO a Adjustment
- An Applied Promotion BELONGS TO a Line Item
- An Applied Promotion BELONGS TO an Invoice

## Log
- No relations yet
