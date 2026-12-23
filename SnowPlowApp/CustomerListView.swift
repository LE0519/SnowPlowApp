import SwiftUI
import SwiftData

struct CustomerListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AuthService.self) private var auth
    @Query(sort: \Customer.name) private var customers: [Customer]
    @State private var showingNewCustomer = false
    @State private var searchText = ""
    @State private var pendingDelete: [Customer] = []
    @State private var confirmDelete = false

    private var filtered: [Customer] {
        let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        if query.isEmpty {
            return customers
        }
        return customers.filter { customer in
            if customer.name.lowercased().contains(query) {
                return true
            }
            return customer.properties.contains { $0.address.lowercased().contains(query) }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(filtered) { customer in
                    NavigationLink {
                        CustomerEditView(customer: customer)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                if customer.properties.contains(where: { $0.isPriorityFlag }) {
                                    Image(systemName: "star.fill")
                                        .foregroundStyle(.orange)
                                }
                                Text(title(for: customer))
                                    .font(.headline)
                            }
                            Text(subtitle(for: customer))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete(perform: auth.canEditCustomers ? requestDelete : nil)
            }
            .overlay {
                if customers.isEmpty {
                    ContentUnavailableView(
                        "No customers yet",
                        systemImage: "person.crop.circle.badge.plus",
                        description: Text(auth.canEditCustomers
                                          ? "Tap + to add your first customer."
                                          : "Your team's customers appear here after syncing.")
                    )
                } else if filtered.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            .navigationTitle("Customers")
            .searchable(text: $searchText, prompt: "Search names or addresses")
            .toolbar {
                if auth.canEditCustomers {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            showingNewCustomer = true
                        } label: {
                            Image(systemName: "plus")
                        }
                    }
                }
            }
            .sheet(isPresented: $showingNewCustomer) {
                NewCustomerView()
            }
            .alert("Delete this customer?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) {
                    for customer in pendingDelete {
                        modelContext.delete(customer)
                    }
                    try? modelContext.save()
                    pendingDelete = []
                }
                Button("Cancel", role: .cancel) {
                    pendingDelete = []
                }
            } message: {
                Text(deleteMessage)
            }
        }
    }

    private var deleteMessage: String {
        let propertyCount = pendingDelete.reduce(0) { $0 + $1.properties.count }
        let who = pendingDelete.count == 1 ? title(for: pendingDelete[0]) : "\(pendingDelete.count) customers"
        return "This deletes \(who), its \(propertyCount) \(propertyCount == 1 ? "property" : "properties"), and their job history. It can't be undone."
    }

    private func requestDelete(at offsets: IndexSet) {
        let list = filtered
        pendingDelete = offsets.compactMap { $0 < list.count ? list[$0] : nil }
        if !pendingDelete.isEmpty {
            confirmDelete = true
        }
    }

    private func title(for customer: Customer) -> String {
        if !customer.name.isEmpty {
            return customer.name
        }
        if let first = customer.properties.first, !first.address.isEmpty {
            return first.address
        }
        return "(No name)"
    }

    private func subtitle(for customer: Customer) -> String {
        let count = customer.properties.count
        var text = count == 1 ? "1 property" : "\(count) properties"
        if !customer.name.isEmpty, let first = customer.properties.first, !first.address.isEmpty {
            text += " \u{2022} " + first.address
        }
        return text
    }
}
