product :accounting, "AN INVENTED EXAMPLE, not a real system: a business owner issues invoices, and an accountant " \
                     "from an accounting office books them"
actor :owner, "a business owner" do
  one :company
end
actor    :accountant, "an accountant from an accounting office"
external :bank,       "the business owner's bank"

place :company, "the business owner's company" do
  accessed_by :owner, :accountant, through: :access
  one :owner
end

define :access, "the right to enter a company: its business owner has it, and so do the accountants the owner let in",
       in: :company, of: [:owner, :accountant]

action :create_company, "to set up a company", creates: :company, by: :owner do
  effect "the business owner gets the right to enter their company", creates: :access
end
action :let_in_accountant, "to let an accountant into the company", creates: :access, by: :owner
action :let_out_accountant, "to take away an accountant's access to the company", deletes: :access, by: :owner do
  never  if: "it is the business owner's own right to enter", because: "a company with no owner has nobody to run it"
  effect "the accountant at once loses access to the invoices and customers of the company"
end

define :customer, "a customer: a company or a person that one sells to", in: :company do
  many :invoices, "the invoices on which it is the buyer", is: :invoice
end
action :add_customer, "to add a customer", creates: :customer, by: :owner

define :invoice, "a sales document issued to a customer", in: :company do
  one    :buyer, "the buyer", is: :customer
  many   :lines, "the lines: what was sold, the net price and the VAT rate"
  states draft: "a draft that can still be corrected", issued: "issued: it has a number and no longer changes",
         paid:  "paid in full"
end

action :draft_invoice, "to prepare an invoice",              creates: :invoice, by: :owner
action :issue,         "to issue an invoice",                changes: :invoice, from: :draft,  to: :issued, by: :owner
action :send,          "to send an invoice to the customer", on:      :invoice, by: :owner
action :mark_paid,     "to mark an invoice as paid",         changes: :invoice, from: :issued, to: :paid,   by: :owner
action :book,          "to book an invoice",                 on:      :invoice, by: :accountant, if: :issued
event  :payment_reported, "the bank reported payment in full", changes: :invoice, from: :issued, to: :paid, via: :bank

scenario :open_the_books, :owner, "to run the company together with an accounting office" do
  step :owner, :create_company
  step :owner, :let_in_accountant
  step :owner, :add_customer
end

scenario :get_paid, :owner, "to get paid for the work done" do
  step :owner,      :draft_invoice
  step :owner,      :issue
  step :owner,      :send
  step :accountant, :book
  step :owner,      :mark_paid, "when the bank did not report the payment itself"
end

scenario :change_accountant, :owner, "to move the bookkeeping to another office" do
  step :owner, :let_out_accountant
  step :owner, :let_in_accountant, "lets in an accountant from the new office"
end

rule :vat, "the VAT amount on an invoice line", about: :invoice, source: "the VAT act" do
  formula ->(net:, rate:) { (net * rate).round(2) }
  example net: 100r,  rate: 0.23r, gives: 23r
  example net: 0.99r, rate: 0.23r, gives: 0.23r
end

question "May the accountant book an invoice that is already paid?", about: :book
