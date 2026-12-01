import Foundation

enum AppPermissions {
    static let viewTasks = "view_tasks"
    static let addTasks = "add_tasks"
    static let editTasks = "edit_tasks"
    static let deleteTasks = "delete_tasks"
    static let createUnassignedTasks = "create_unassigned_tasks"
    static let changeStatus = "change_status"
    static let taskLabels = "task_labels"

    static let viewSubTasks = "view_sub_tasks"
    static let addSubTasks = "add_sub_tasks"
    static let editSubTasks = "edit_sub_tasks"
    static let deleteSubTasks = "delete_sub_tasks"

    static let viewTaskComments = "view_task_comments"
    static let addTaskComments = "add_task_comments"
    static let editTaskComments = "edit_task_comments"
    static let deleteTaskComments = "delete_task_comments"

    static let viewTaskNotes = "view_task_notes"
    static let addTaskNotes = "add_task_notes"
    static let editTaskNotes = "edit_task_notes"
    static let deleteTaskNotes = "delete_task_notes"

    static let viewTaskFiles = "view_task_files"
    static let addTaskFiles = "add_task_files"
    static let deleteTaskFiles = "delete_task_files"

    static let viewProjects = "view_projects"
    static let addProjects = "add_projects"
    static let editProjects = "edit_projects"
    static let deleteProjects = "delete_projects"
    static let viewProjectMembers = "view_project_members"
    static let addProjectMembers = "add_project_members"
    static let viewProjectMilestones = "view_project_milestones"
    static let addProjectMilestones = "add_project_milestones"
    static let editProjectMilestones = "edit_project_milestones"
    static let deleteProjectMilestones = "delete_project_milestones"
    static let viewProjectFiles = "view_project_files"
    static let addProjectFiles = "add_project_files"
    static let deleteProjectFiles = "delete_project_files"
    static let viewProjectDiscussions = "view_project_discussions"
    static let addProjectDiscussions = "add_project_discussions"
    static let editProjectDiscussions = "edit_project_discussions"
    static let deleteProjectDiscussions = "delete_project_discussions"

    static let viewLeave = "view_leave"
    static let addLeave = "add_leave"
    static let approveOrRejectLeaves = "approve_or_reject_leaves"

    static let viewExpenses = "view_expenses"
    static let addExpenses = "add_expenses"
    static let approveExpenses = "approve_expenses"

    static let viewTimelogs = "view_timelogs"
    static let addTimelogs = "add_timelogs"
    static let approveTimelogs = "approve_timelogs"

    static let viewReimbursements = "view_reimbursements"
    static let addReimbursements = "add_reimbursements"
    static let viewPettycashes = "view_pettycashes"
    static let addPettycashes = "add_pettycashes"
    static let viewInvoices = "view_invoices"
    static let viewPayments = "view_payments"
    static let viewFinanceDashboard = "view_finance_dashboard"

    static let viewTickets = "view_tickets"
    static let addTickets = "add_tickets"
    static let editTickets = "edit_tickets"
    static let deleteTickets = "delete_tickets"

    static let viewEmployees = "view_employees"
    static let viewAttendance = "view_attendance"

    static let manageRolePermissionSetting = "manage_role_permission_setting"
}
