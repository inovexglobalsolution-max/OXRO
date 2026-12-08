# OXRO --- Centralized Bill Summary & Invoice Configuration

**Document purpose:** Backend implementation reference for consistent
billing across Cart, Checkout, Order Details, and Invoice.

**Source of truth:** Backend calculation service and backend
configuration. Flutter must only display the finalized values returned
by the backend.

------------------------------------------------------------------------

## 1. Scope

Apply the same billing engine and finalized bill data to:

1.  Cart Page
2.  Checkout Page
3.  Order Details
4.  Customer Invoice / Receipt

Keep each screen's existing layout and navigation. Update only the
bill-summary areas required to display the common billing fields. Do not
modify unrelated features.

## 2. Architecture

``` text
Cart / Order / Restaurant data
        + Delivery distance
        + Payment method
        + Backend charge/tax configuration
                    |
                    v
          Backend Bill Calculation
                    |
                    v
       Persisted / finalized bill snapshot
                    |
                    v
       Cart / Checkout / Order Details / Invoice
          (Flutter displays values only)
```

Backend is the only source of truth. Do not calculate GST, delivery fee,
platform fee, COD fee, discounts, totals, or round-off independently in
Flutter.

Use the existing project API, model, and calculation conventions.
Inspect and reuse existing implementations before creating anything new.

## 3. Reference values supplied for verification

These are the reference values in the supplied OXRO requirement
document. Preserve them as reference inputs; do not silently change
them.

  Component                              Reference value
  ------------------------------------ -----------------
  Food / Item Total                              ₹280.00
  Food GST rate                                       5%
  Food GST                                        ₹14.00
  Delivery Partner Fee                            ₹24.00
  Delivery GST rate                                   5%
  Delivery GST                                     ₹1.20
  Platform Fee                                    ₹14.39
  Platform GST reference value                     ₹2.70
  Pay on Delivery Fee                              ₹3.00
  COD GST reference value                          ₹0.72
  Total GST                                       ₹18.62
  Other Charges (document reference)              ₹42.99
  Grand Total (document reference)               ₹341.61
  Cash Round Off                                   ₹0.39
  Final Amount Payable                           ₹342.00

**Important:** The above values contain arithmetic/configuration
mismatches listed in Section 8. Do not force an incorrect total into
production merely to match the example. Resolve the mismatch against the
authoritative existing backend configuration and an approved business
rule before enabling the reference example as a passing test.

## 4. Backend configuration --- recommended structure

Store changeable rates and fixed charges in the existing backend
configuration/database mechanism. Do not store runtime billing values in
a prompt, Flutter constants, or a static documentation file.

Illustrative configuration structure (adapt names and storage to the
existing backend):

``` json
{
  "taxConfig": {
    "defaultFoodGstRate": 5,
    "deliveryGstRate": 5,
    "platformGstRate": 18,
    "codGstRate": 18
  },
  "charges": {
    "platformFee": 14.39,
    "codFee": 3.00,
    "smallCartFee": 0.00
  },
  "deliveryPricing": [
    { "minKm": 0, "maxKm": 2, "fee": 25 },
    { "minKm": 2, "maxKm": 3, "fee": 33 },
    { "minKm": 3, "maxKm": 4, "fee": 41 },
    { "minKm": 4, "maxKm": 5, "fee": 49 },
    { "minKm": 5, "maxKm": 6, "fee": 57 },
    { "minKm": 6, "maxKm": 7, "fee": 65 },
    { "minKm": 7, "maxKm": 9, "fee": 73 }
  ],
  "deliveryAbove9Km": {
    "baseFee": 73,
    "additionalFeePerKm": 8
  }
}
```

This is a proposed logical shape, not a demand to create a parallel
configuration system. First inspect the current backend and reuse its
authoritative settings.

### Configuration ownership

-   Food GST: backend restaurant/food tax configuration. Use a temporary
    backend default of 5% only until restaurant-side tax data is
    integrated.
-   Delivery fee: backend delivery-pricing configuration, based on the
    delivery distance supplied/resolved by the backend.
-   Delivery GST: backend tax configuration, calculated from the
    applicable delivery fee.
-   Platform fee: existing authoritative backend configured value;
    reference ₹14.39.
-   Platform GST: existing authoritative backend tax configuration;
    document reference ₹2.70 must be reconciled with the stated 18%
    rate.
-   COD fee: existing authoritative backend configured value; reference
    ₹3.00.
-   COD GST: existing authoritative backend tax configuration; document
    reference ₹0.72 must be reconciled with the stated 18% rate.
-   Small cart fee and discounts: use existing backend business rules.
    Do not invent new rules.

Configuration changes should not require a customer Flutter app code
change.

## 5. Delivery partner pricing table

Calculate delivery fee in the backend only.

  Delivery distance                            Fee
  ------------------- ----------------------------
  0--2 km                                      ₹25
  2--3 km                                      ₹33
  3--4 km                                      ₹41
  4--5 km                                      ₹49
  5--6 km                                      ₹57
  6--7 km                                      ₹65
  7--9 km                                      ₹73
  Above 9 km            ₹73 + ₹8 per additional km

Examples supplied in the requirement:

  Distance     Expected fee
  ---------- --------------
  1.5 km                ₹25
  2.5 km                ₹33
  3.5 km                ₹41
  4.5 km                ₹49
  5.5 km                ₹57
  6.5 km                ₹65
  8 km                  ₹73
  10 km                 ₹81
  11 km                 ₹89

**Boundary rule to confirm:** The source table overlaps at exact
boundaries (for example, 2 km). Define inclusive/exclusive interval
handling in one backend function. Also define how fractional kilometres
above 9 km are rounded/billed. Do not guess these rules.

## 6. Dynamic dependencies

Only these dependencies are requested:

1.  Food amount and restaurant food-tax configuration → Food GST.
2.  Delivery distance → Delivery Partner Fee → Delivery GST.
3.  Payment method → whether COD fee and COD GST apply.

Do not make platform fee or COD fee change merely because food amount or
delivery distance changes. Preserve existing configuration for those
charges.

### COD vs online payment

-   COD / Pay on Delivery: include COD fee and applicable COD GST.
-   UPI / card / net banking / other online methods: exclude COD fee and
    COD GST.
-   Backend determines payment-method applicability. Flutter displays
    the returned bill.

### Free delivery

If an existing promotion or business rule makes delivery free, the
backend should return delivery fee as zero and identify it as free where
appropriate. Do not remove applicable taxes or other charges unless the
backend's tax/business rules say so.

## 7. Customer-facing bill fields

Use the same finalized bill data on Cart, Checkout, Order Details, and
Invoice. Adapt presentation to each screen, but do not independently
recalculate.

Recommended customer-facing rows:

-   Item Total
-   Product Discount (when applicable)
-   GST (Govt. Taxes) --- combined applicable GST
-   Delivery Partner Fee (show FREE when backend says zero/free)
-   Small Cart Fee (only when applicable)
-   Platform Fee
-   Pay on Delivery Fee (only when applicable)
-   Grand Total
-   Cash Round Off (when applicable)
-   To Pay / Final Amount Payable

Do not expose separate Food GST, Delivery GST, Platform GST, or COD GST
rows unless the existing approved customer design explicitly requires
them. Keep detailed tax components in the backend bill breakdown for
audit/debugging.

For Order Details and Invoice, use the finalized bill snapshot for that
order. Do not recalculate an old order using today's fee/tax
configuration.

## 8. Mismatches requiring resolution before the reference test can pass

The supplied reference document says:

-   Food GST ₹14.00
-   Delivery GST ₹1.20
-   Platform GST ₹2.70
-   COD GST ₹0.72
-   Total GST ₹18.62
-   Delivery fee ₹24.00
-   Platform fee ₹14.39
-   COD fee ₹3.00
-   Other Charges ₹42.99
-   Grand Total ₹341.61
-   Round Off ₹0.39
-   Payable ₹342.00

The component values add up as follows:

-   GST components: ₹14.00 + ₹1.20 + ₹2.70 + ₹0.72 = **₹18.62** (matches
    the stated Total GST).
-   Non-GST charges listed: ₹24.00 + ₹14.39 + ₹3.00 = **₹41.39**.
-   Item total + listed non-GST charges + total GST: ₹280.00 + ₹41.39 +
    ₹18.62 = **₹340.01**, not ₹341.61.
-   Stated Grand Total ₹341.61 less Item Total ₹280.00 less GST ₹18.62 =
    **Other Charges ₹42.99** (matches the document's arithmetic
    definition, but not the sum of the listed fee components).
-   ₹341.61 + ₹0.39 = **₹342.00** (round-off relationship matches).
-   18% of ₹14.39 is approximately ₹2.59, not ₹2.70.
-   18% of ₹3.00 is ₹0.54, not ₹0.72.
-   The delivery pricing table gives ₹41 for 3.1 km if the 3--4 km tier
    applies, while the reference example uses ₹24. The reference
    distance or the authoritative delivery pricing rule must be
    confirmed.

**Required action:** Inspect existing backend tax/fee configuration and
historical bill logic. Identify whether the reference values represent
legacy configuration, a special tax-inclusive calculation, or a typo.
Record the approved resolution. Do not silently change the source values
or manufacture an unexplained ₹1.60 adjustment.

## 9. API response contract

Reuse the existing Bill Summary API/model if available. The following is
an illustrative response shape only; align naming and types with the
project.

``` json
{
  "currency": "INR",
  "itemTotal": 280.00,
  "productDiscount": 0.00,
  "foodGst": 14.00,
  "deliveryPartnerFee": 24.00,
  "deliveryGst": 1.20,
  "platformFee": 14.39,
  "platformGst": 2.70,
  "payOnDeliveryFee": 3.00,
  "payOnDeliveryGst": 0.72,
  "smallCartFee": 0.00,
  "totalGst": 18.62,
  "otherCharges": 42.99,
  "grandTotal": 341.61,
  "cashRoundOff": 0.39,
  "finalAmountPayable": 342.00,
  "paymentMethod": "COD",
  "deliveryDistanceKm": 0.0,
  "isDeliveryFree": false,
  "calculationVersion": "1"
}
```

The example fields above preserve the supplied reference values,
including unresolved mismatches. Do not use this sample as a production
calculation result until Section 8 is resolved. Omit COD fields or
return zero/not-applicable consistently for online payment according to
existing API conventions.

## 10. Cart discount and total handling

The Cart screenshot shows Item Total ₹1,407, Product Discount ₹546,
Delivery Fee FREE, Small Cart Fee FREE, Platform Fee ₹14.99, and To Pay
₹1,421.99.

Inspect the existing cart/backend logic to determine whether Item Total
is before or after discount. Apply the discount exactly once. Do not
subtract it again if Item Total is already net of discount. Preserve
existing offer eligibility and discount rules.

Do not assume the cart screenshot's Platform Fee ₹14.99 overrides the
document's reference ₹14.39; inspect the authoritative existing
configuration and confirm which applies to the relevant
environment/order.

## 11. Implementation inspection checklist

Before editing:

1.  Inspect backend order/cart/bill calculation services.
2.  Inspect existing bill summary API routes/controllers and response
    models.
3.  Inspect Flutter cart, checkout, order-details, and invoice bill
    widgets/models.
4.  Find all existing calculation locations, including any Flutter-side
    calculations.
5.  Inspect payment-method handling.
6.  Inspect delivery-distance source and pricing logic.
7.  Inspect restaurant/food tax fields and existing tax configuration.
8.  Inspect discount handling and whether item total is gross or net.
9.  Inspect why the current app returns HTTP 404 for the bill request.
10. Reuse existing logic; avoid duplicate or conflicting calculation
    engines.

Then make the smallest safe changes within the Bill Summary / Invoice
scope. Do not change unrelated order, restaurant, customer, address,
tracking, navigation, payment, or cart functionality.

## 12. Validation requirements

Test at minimum:

1.  Reference order: validate every component and the resolved total
    after Section 8 is approved.
2.  Food amount changes: food GST changes; delivery fee/GST and fixed
    configured fees do not change because of food amount.
3.  Distance changes: delivery fee and delivery GST change; food GST and
    fixed configured fees do not change because of distance.
4.  COD: COD fee and COD GST apply.
5.  Online payment: COD fee and COD GST do not apply.
6.  Free delivery: delivery fee is zero/free as returned by backend,
    with remaining charges handled correctly.
7.  Discount: product discount is applied once only.
8.  Restaurant tax integration: food GST can be sourced from
    restaurant/backend configuration without a customer UI rewrite.
9.  Consistency: Cart and Checkout previews match the final order bill;
    Order Details and Invoice match the persisted finalized order
    snapshot.
10. API failure: handle missing/error bill response safely; investigate
    and fix the current HTTP 404 rather than displaying misleading zero
    amounts.

## 13. Completion report

After implementation, report:

1.  Files changed.
2.  Backend calculation/configuration changes.
3.  API/model changes.
4.  Flutter bill-summary display changes.
5.  Test cases executed and results.
6.  Existing authoritative configuration preserved.
7.  Mismatches/ambiguities and their approved resolution.
8.  HTTP 404 investigation and outcome.

**Final rule:** One backend billing engine, one finalized bill
response/snapshot, and consistent customer-facing amounts across Cart,
Checkout, Order Details, and Invoice. Flutter is display-only.
