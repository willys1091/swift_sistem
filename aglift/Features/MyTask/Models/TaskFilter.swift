import Foundation

struct TaskFilter: Hashable {
    let boardColumnSlug: String?
    let priority: String?
    let search: String?
    let from: String?
    let to: String?
    let sort: String
    let order: String
    let categoryId: Int?
    let scope: String?
    let due: String?
    let dueDays: Int?

    init(
        boardColumnSlug: String? = nil,
        priority: String? = nil,
        search: String? = nil,
        from: String? = nil,
        to: String? = nil,
        sort: String = "created_at",
        order: String = "desc",
        categoryId: Int? = nil,
        scope: String? = nil,
        due: String? = nil,
        dueDays: Int? = nil
    ) {
        self.boardColumnSlug = boardColumnSlug
        self.priority = priority
        self.search = search
        self.from = from
        self.to = to
        self.sort = sort
        self.order = order
        self.categoryId = categoryId
        self.scope = scope
        self.due = due
        self.dueDays = dueDays
    }

    func copyWith(
        boardColumnSlug: String?? = nil,
        priority: String?? = nil,
        search: String?? = nil,
        from: String?? = nil,
        to: String?? = nil,
        sort: String? = nil,
        order: String? = nil,
        categoryId: Int?? = nil,
        scope: String?? = nil,
        due: String?? = nil,
        dueDays: Int?? = nil
    ) -> TaskFilter {
        TaskFilter(
            boardColumnSlug: boardColumnSlug == nil ? self.boardColumnSlug : boardColumnSlug!,
            priority: priority == nil ? self.priority : priority!,
            search: search == nil ? self.search : search!,
            from: from == nil ? self.from : from!,
            to: to == nil ? self.to : to!,
            sort: sort ?? self.sort,
            order: order ?? self.order,
            categoryId: categoryId == nil ? self.categoryId : categoryId!,
            scope: scope == nil ? self.scope : scope!,
            due: due == nil ? self.due : due!,
            dueDays: dueDays == nil ? self.dueDays : dueDays!
        )
    }

    func toQueryParams() -> QueryParams {
        var params = QueryParams()
        if let boardColumnSlug { params["status"] = boardColumnSlug }
        if let priority { params["priority"] = priority }
        if let search, !search.isEmpty { params["search"] = search }
        if let from { params["from"] = from }
        if let to { params["to"] = to }
        if let categoryId { params["category_id"] = categoryId }
        if let scope { params["scope"] = scope }
        if let due { params["due"] = due }
        if due != nil, let dueDays { params["due_days"] = dueDays }
        params["sort"] = sort
        params["order"] = order
        return params
    }

    var activeCount: Int {
        var count = 0
        if boardColumnSlug != nil { count += 1 }
        if priority != nil { count += 1 }
        if from != nil || to != nil { count += 1 }
        if categoryId != nil { count += 1 }
        if scope != nil || due != nil { count += 1 }
        if sort != "created_at" || order != "desc" { count += 1 }
        return count
    }

    var hasActiveFilter: Bool { activeCount > 0 || (search.map { !$0.isEmpty } ?? false) }
}
