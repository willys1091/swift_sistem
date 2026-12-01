import Foundation

struct AccessRules {
    let perm: PermissionViewModel
    let userId: Int?

    init(perm: PermissionViewModel, userId: Int?) {
        self.perm = perm
        self.userId = userId
    }

    init(perm: PermissionViewModel, entity: EntityViewModel) {
        self.init(perm: perm, userId: entity.selectedEntity?.id)
    }

    private var open: Bool { !perm.isInitialized }

    private func type(_ name: String) -> PermissionType? { perm.typeOf(name) }

    private func has(_ name: String) -> Bool { open || perm.can(name) }

    private func allOrAdded(_ name: String) -> Bool {
        let t = type(name)
        return t == .all || t == .added
    }

    private func isMe(_ id: Int?) -> Bool { userId == nil || id == userId }

    private func ownOrAll(_ name: String, _ ownerId: Int?) -> Bool {
        if open { return true }
        switch type(name) {
        case .all: return true
        case .added, .owned, .both: return isMe(ownerId)
        default: return false
        }
    }

    private func addedOrAll(_ name: String, _ own: Bool) -> Bool {
        if open { return true }
        switch type(name) {
        case .all: return true
        case .added: return own
        default: return false
        }
    }

    private func taskOwner(_ t: TaskModel) -> Bool {
        userId == nil || t.members.contains { $0.id == userId }
    }

    private func taskAdder(_ t: TaskModel) -> Bool { isMe(t.addedById) || isMe(t.createdById) }

    private func taskMatch(_ name: String, _ t: TaskModel) -> Bool {
        switch type(name) {
        case .all: return true
        case .added: return taskAdder(t)
        case .owned: return taskOwner(t)
        case .both: return taskOwner(t) || taskAdder(t)
        default: return false
        }
    }

    private func projectAdmin(_ t: TaskModel) -> Bool {
        t.projectId != nil
            && ((t.canEdit == true && !taskMatch(AppPermissions.editTasks, t))
                || (t.canDelete == true && !taskMatch(AppPermissions.deleteTasks, t))
                || (t.canChangeStatus == true && !taskMatch(AppPermissions.changeStatus, t)))
    }

    private func taskAccess(_ name: String, _ t: TaskModel?) -> Bool {
        guard let t else { return true }
        return open || projectAdmin(t) || taskMatch(name, t)
    }

    private func addActivity(_ name: String, _ t: TaskModel?) -> Bool {
        guard let t else { return true }
        if open || projectAdmin(t) { return true }
        let owner = taskOwner(t)
        switch type(name) {
        case .all: return true
        case .added, .both: return owner || isMe(t.addedById)
        case .owned: return owner
        default: return false
        }
    }

    private func changeSubTask(_ name: String, _ t: TaskModel?, _ s: SubTaskModel) -> Bool {
        guard let t else { return true }
        if open || projectAdmin(t) { return true }
        return addedOrAll(name, isMe(s.addedBy?.id) || s.members.contains { $0.id == userId })
    }

    var canViewSubTasks: Bool { open || allOrAdded(AppPermissions.viewSubTasks) }

    func canAddSubTask(_ t: TaskModel?) -> Bool { taskAccess(AppPermissions.addSubTasks, t) }

    func canEditSubTask(_ t: TaskModel?, _ s: SubTaskModel) -> Bool {
        changeSubTask(AppPermissions.editSubTasks, t, s)
    }

    func canDeleteSubTask(_ t: TaskModel?, _ s: SubTaskModel) -> Bool {
        changeSubTask(AppPermissions.deleteSubTasks, t, s)
    }

    func canToggleSubTask(_ t: TaskModel?, _ s: SubTaskModel) -> Bool {
        canEditSubTask(t, s) || (t?.canChangeStatus ?? taskAccess(AppPermissions.changeStatus, t))
    }

    func canDeleteSubTaskFile(_ uploaderId: Int?) -> Bool {
        addedOrAll(AppPermissions.deleteSubTasks, isMe(uploaderId))
    }

    var canViewComments: Bool { has(AppPermissions.viewTaskComments) }

    var canViewNotes: Bool { has(AppPermissions.viewTaskNotes) }

    func canAddComment(_ t: TaskModel?) -> Bool { addActivity(AppPermissions.addTaskComments, t) }

    func canAddNote(_ t: TaskModel?) -> Bool { addActivity(AppPermissions.addTaskNotes, t) }

    func canEditComment(_ authorId: Int?) -> Bool { ownOrAll(AppPermissions.editTaskComments, authorId) }

    func canDeleteComment(_ authorId: Int?) -> Bool { ownOrAll(AppPermissions.deleteTaskComments, authorId) }

    func canEditNote(_ authorId: Int?) -> Bool { ownOrAll(AppPermissions.editTaskNotes, authorId) }

    func canDeleteNote(_ authorId: Int?) -> Bool { ownOrAll(AppPermissions.deleteTaskNotes, authorId) }

    var canViewTaskFiles: Bool { open || allOrAdded(AppPermissions.viewTaskFiles) }

    var canViewAllTaskFiles: Bool { open || type(AppPermissions.viewTaskFiles) == .all }

    func canAddTaskFiles(_ t: TaskModel?) -> Bool {
        guard let t else { return true }
        if open || projectAdmin(t) || isMe(t.addedById) { return true }
        switch type(AppPermissions.addTaskFiles) {
        case .all: return true
        case .added, .owned, .both: return taskOwner(t)
        default: return false
        }
    }

    func canDeleteTaskFile(_ uploaderId: Int?) -> Bool { ownOrAll(AppPermissions.deleteTaskFiles, uploaderId) }

    private func isProjectAdmin(_ p: ProjectModel?) -> Bool {
        guard let p, let adminId = p.projectAdminId else { return false }
        return isMe(adminId)
    }

    var canViewProjectMembers: Bool { has(AppPermissions.viewProjectMembers) }

    func canAddProjectMembers(_ p: ProjectModel?) -> Bool {
        open || p == nil || isProjectAdmin(p) || allOrAdded(AppPermissions.addProjectMembers)
    }

    func canViewMilestones(_ p: ProjectModel?) -> Bool {
        if open || isProjectAdmin(p) || allOrAdded(AppPermissions.addTasks) { return true }
        let t = type(AppPermissions.viewProjectMilestones)
        return t == .all || t == .added || t == .owned
    }

    var canViewDiscussions: Bool { open || allOrAdded(AppPermissions.viewProjectDiscussions) }

    var canAddDiscussion: Bool { has(AppPermissions.addProjectDiscussions) }

    var canEditDiscussion: Bool { open || allOrAdded(AppPermissions.editProjectDiscussions) }

    var canDeleteDiscussion: Bool { open || allOrAdded(AppPermissions.deleteProjectDiscussions) }

    func canEditDiscussionReply(_ authorId: Int?) -> Bool {
        addedOrAll(AppPermissions.editProjectDiscussions, isMe(authorId))
    }

    func canDeleteDiscussionReply(_ authorId: Int?) -> Bool {
        addedOrAll(AppPermissions.deleteProjectDiscussions, isMe(authorId))
    }

    var canAddTicket: Bool { has(AppPermissions.addTickets) }

    func canEditTicket(_ t: TicketModel) -> Bool {
        if open { return true }
        let agent = isMe(t.agentId)
        switch type(AppPermissions.editTickets) {
        case .all: return true
        case .owned: return isMe(t.user?.id) || agent
        case .added: return isMe(t.addedById) || agent
        case .both: return isMe(t.user?.id) || isMe(t.addedById) || agent
        default: return false
        }
    }

    var canReplyTicket: Bool { has(AppPermissions.addTickets) }

    func canEditTicketReply(_ authorId: Int?) -> Bool {
        open || (perm.can(AppPermissions.editTickets)
            && (type(AppPermissions.editTickets) == .all || isMe(authorId)))
    }

    func canDeleteTicketReply(_ authorId: Int?) -> Bool {
        open || (perm.can(AppPermissions.deleteTickets)
            && (type(AppPermissions.deleteTickets) == .all || isMe(authorId)))
    }
}
