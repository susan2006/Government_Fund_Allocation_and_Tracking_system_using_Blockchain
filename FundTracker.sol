// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract FundTracker {
    
    address public stateAdmin;

    enum MilestoneStatus { Pending, Approved, Rejected }

    struct Milestone {
        string description;
        uint256 amountRequired;
        MilestoneStatus status;
        bool isPaid;
    }

    struct Project {
        uint256 id;
        string name;
        uint256 totalBudget;
        uint256 remainingBudget;
        address contractor;
        bool isActive;
        uint256 milestoneCount;
        mapping(uint256 => Milestone) milestones;
    }

    uint256 public projectCount;
    mapping(uint256 => Project) private projects;

    // Events for transparent tracking and frontend listening
    event ProjectCreated(uint256 indexed projectId, string name, uint256 totalBudget, address contractor);
    event MilestoneAdded(uint256 indexed projectId, uint256 indexed milestoneId, string description, uint256 amount);
    event MilestoneApproved(uint256 indexed projectId, uint256 indexed milestoneId);
    event FundsDisbursed(uint256 indexed projectId, uint256 indexed milestoneId, address contractor, uint256 amount);

    modifier onlyAdmin() {
        require(msg.sender == stateAdmin, "Only the State Admin can perform this action");
        _;
    }

    constructor() {
        stateAdmin = msg.sender; // The government body deploying the contract
    }

    /// @notice Create a new government project and allocate funds to it
    /// @param _name Name of the project (e.g., "Highway 42 Repair")
    /// @param _contractor The crypto wallet address of the assigned contractor
    function createProject(string memory _name, address _contractor) public payable onlyAdmin {
        require(msg.value > 0, "Must allocate a budget greater than 0");
        require(_contractor != address(0), "Invalid contractor address");

        projectCount++;
        Project storage newProject = projects[projectCount];
        newProject.id = projectCount;
        newProject.name = _name;
        newProject.totalBudget = msg.value;
        newProject.remainingBudget = msg.value;
        newProject.contractor = _contractor;
        newProject.isActive = true;

        emit ProjectCreated(projectCount, _name, msg.value, _contractor);
    }

    /// @notice Breakdown the project into specific milestones/stages
    function addMilestone(uint256 _projectId, string memory _description, uint256 _amountRequired) public onlyAdmin {
        Project storage project = projects[_projectId];
        require(project.isActive, "Project is not active");
        require(project.remainingBudget >= _amountRequired, "Not enough allocated budget left for this milestone");

        uint256 milestoneId = project.milestoneCount;
        project.milestones[milestoneId] = Milestone({
            description: _description,
            amountRequired: _amountRequired,
            status: MilestoneStatus.Pending,
            isPaid: false
        });

        project.remainingBudget -= _amountRequired;
        project.milestoneCount++;

        emit MilestoneAdded(_projectId, milestoneId, _description, _amountRequired);
    }

    /// @notice Admin verifies the work done and approves the milestone, triggering automatic payment
    function approveAndPayMilestone(uint256 _projectId, uint256 _milestoneId) public onlyAdmin {
        Project storage project = projects[_projectId];
        require(project.isActive, "Project is not active");
        
        Milestone storage milestone = project.milestones[_milestoneId];
        require(milestone.status == MilestoneStatus.Pending, "Milestone already processed");
        require(!milestone.isPaid, "Milestone already paid");

        milestone.status = MilestoneStatus.Approved;
        milestone.isPaid = true;

        // Automatically transfer funds to the contractor's wallet address
        (bool success, ) = payable(project.contractor).call{value: milestone.amountRequired}("");
        require(success, "Fund transfer failed");

        emit MilestoneApproved(_projectId, _milestoneId);
        emit FundsDisbursed(_projectId, _milestoneId, project.contractor, milestone.amountRequired);
    }

    /// @notice Fetch basic project details (External view for transparency)
    function getProjectDetails(uint256 _projectId) public view returns (
        string memory name, 
        uint256 totalBudget, 
        uint256 remainingBudget, 
        address contractor, 
        bool isActive
    ) {
        Project storage project = projects[_projectId];
        return (project.name, project.totalBudget, project.remainingBudget, project.contractor, project.isActive);
    }

    /// @notice Fetch specific milestone details for a project
    function getMilestoneDetails(uint256 _projectId, uint256 _milestoneId) public view returns (
        string memory description,
        uint256 amountRequired,
        MilestoneStatus status,
        bool isPaid
    ) {
        Milestone storage milestone = projects[_projectId].milestones[_milestoneId];
        return (milestone.description, milestone.amountRequired, milestone.status, milestone.isPaid);
    }
}
