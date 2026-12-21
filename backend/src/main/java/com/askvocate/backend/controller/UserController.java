package com.askvocate.backend.controller;

import com.askvocate.backend.dto.ClientSignUp;
import com.askvocate.backend.dto.LawyerExperiencedSignup;
import com.askvocate.backend.dto.LawyerFresherSignup;
import com.askvocate.backend.service.ClientService;
import com.askvocate.backend.service.LawyerExperiencedService;
import com.askvocate.backend.service.LawyerFresherService;
import jakarta.validation.Valid;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/**
 * Handles user registration and profile retrieval for all 3 roles.
 * Base path: /api/users
 */
@RestController
    @RequestMapping("/api/users")
public class UserController {

    private static final Logger log = LoggerFactory.getLogger(UserController.class);

    @Autowired
    private ClientService clientService;

    @Autowired
    private LawyerFresherService lawyerFresherService;

    @Autowired
    private LawyerExperiencedService lawyerExperiencedService;

    @Autowired
    private com.askvocate.backend.service.AuthService authService;
    @Autowired
    private com.askvocate.backend.service.AppSessionService appSessions;

    @Autowired
    private com.askvocate.backend.service.EmailAccountService emailAccountService;

    private String tokenFor(Object user, String role) {
        String id;
        if (user instanceof com.askvocate.backend.model.ClientProfile profile) id = profile.getId();
        else if (user instanceof com.askvocate.backend.model.LawyerFresherProfile profile) id = profile.getId();
        else if (user instanceof com.askvocate.backend.model.LawyerExperiencedProfile profile) id = profile.getId();
        else throw new IllegalStateException("Unsupported user profile");
        return appSessions.issue(id, role);
    }

    // ─── Authentication ───────────────────────────────────────────────────────

    @PostMapping("/login")
    public ResponseEntity<?> login(@Valid @RequestBody com.askvocate.backend.dto.LoginRequest dto) {
        log.info("--> Endpoint Hit: POST /api/users/login | Email: {}", dto.getEmail());
        var data = authService.login(dto);
        log.info("<-- Login Successful | Email: {} | Role: {}", dto.getEmail(), data.get("role"));
        return ResponseEntity.ok(Map.of(
                "success", true,
                "message", "Login successful",
                "role", data.get("role"),
                "user", data.get("user"),
                "appToken", tokenFor(data.get("user"), String.valueOf(data.get("role")))
        ));
    }

    // ─── Google Sign-In ──────────────────────────────────────────────

    /**
     * POST /api/users/auth/google
     * Body: { "idToken": "<Google ID token from Credential Manager>" }
     * Without targetRole this only signs in an existing account (never creates one).
     * With targetRole ("CLIENT", "LAWYER_FRESHER", "LAWYER_EXPERIENCED") it is the
     * sign-up flow and creates the account on first use.
     */
    @PostMapping("/auth/google")
    public ResponseEntity<?> googleAuth(@Valid @RequestBody com.askvocate.backend.dto.GoogleAuthRequest dto) {
        log.info("--> Endpoint Hit: POST /api/users/auth/google | targetRole: {}", dto.getTargetRole());
        try {
            var data = authService.loginWithGoogle(dto.getIdToken(), dto.getTargetRole());
            log.info("<-- Google auth successful | Role: {} | isNewUser: {}",
                    data.get("role"), data.get("isNewUser"));
            Map<String, Object> response = new java.util.HashMap<>();
            response.put("success", true);
            response.put("message", data.get("isNewUser").equals(true)
                    ? "Account created with Google" : "Login successful");
            response.put("role", data.get("role"));
            response.put("user", data.get("user"));
            response.put("appToken", tokenFor(data.get("user"), String.valueOf(data.get("role"))));
            response.put("profileImageUrl", data.get("profileImageUrl"));
            return ResponseEntity.ok(response);
        } catch (IllegalArgumentException e) {
            log.warn("<-- Google auth rejected: {}", e.getMessage());
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).body(Map.of(
                    "success", false,
                    "error", e.getMessage()
            ));
        } catch (Exception e) {
            log.error("<-- Google auth failed unexpectedly", e);
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body(Map.of(
                    "success", false,
                    "error", "Could not verify Google sign-in. Try again."
            ));
        }
    }

    // ─── Registration ────────────────────────────────────────────────────────

    @PostMapping("/register/client")
    public ResponseEntity<?> registerClient(@Valid @RequestBody ClientSignUp dto) {
        log.info("--> Endpoint Hit: POST /api/users/register/client | Email: {}", dto.getEmail());
        emailAccountService.requireAvailable(dto.getEmail());
        var profile = clientService.register(dto);
        log.info("<-- Client Successfully Stored in MongoDB | ID: {} | Email: {}", profile.getId(), profile.getEmail());
        return ResponseEntity.ok(Map.of(
                "success", true,
                "message", "Client registered successfully",
                "user", profile,
                "appToken", tokenFor(profile, "CLIENT")
        ));
    }

    @PostMapping("/register/lawyer/fresher")
    public ResponseEntity<?> registerLawyerFresher(@Valid @RequestBody LawyerFresherSignup dto) {
        log.info("--> Endpoint Hit: POST /api/users/register/lawyer/fresher | Email: {}", dto.getEmail());
        emailAccountService.requireAvailable(dto.getEmail());
        var profile = lawyerFresherService.register(dto);
        log.info("<-- Lawyer Fresher Successfully Stored in MongoDB | ID: {} | Email: {}", profile.getId(), profile.getEmail());
        return ResponseEntity.ok(Map.of(
                "success", true,
                "message", "Fresher lawyer registered successfully.",
                "user", profile,
                "appToken", tokenFor(profile, "LAWYER_FRESHER")
        ));
    }

    @PostMapping("/register/lawyer/experienced")
    public ResponseEntity<?> registerLawyerExperienced(@Valid @RequestBody LawyerExperiencedSignup dto) {
        log.info("--> Endpoint Hit: POST /api/users/register/lawyer/experienced | Email: {}", dto.getEmail());
        emailAccountService.requireAvailable(dto.getEmail());
        var profile = lawyerExperiencedService.register(dto);
        log.info("<-- Lawyer Experienced Successfully Stored in MongoDB | ID: {} | Email: {}", profile.getId(), profile.getEmail());
        return ResponseEntity.ok(Map.of(
                "success", true,
                "message", "Experienced lawyer registered successfully.",
                "user", profile,
                "appToken", tokenFor(profile, "LAWYER_EXPERIENCED")
        ));
    }

    // ─── Profile Fetch ───────────────────────────────────────────────────────

    /** Revokes the current app token so it can no longer be used. */
    @PostMapping("/logout")
    @org.springframework.web.bind.annotation.ResponseStatus(HttpStatus.NO_CONTENT)
    public void logout(
            @RequestHeader(value = "Authorization", required = false) String authorization) {
        appSessions.revoke(authorization);
    }

    /** Validates the app token and confirms the account still exists. */
    @GetMapping("/session")
    public ResponseEntity<?> session(
            @RequestHeader(value = "Authorization", required = false) String authorization) {
        var account = appSessions.requireAccount(authorization);
        boolean exists = switch (account.role()) {
            case "CLIENT" -> clientService.findById(account.userId()).isPresent();
            case "LAWYER_FRESHER" -> lawyerFresherService.findById(account.userId()).isPresent();
            case "LAWYER_EXPERIENCED" -> lawyerExperiencedService.findById(account.userId()).isPresent();
            default -> false;
        };
        if (!exists) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND)
                    .body(Map.of("success", false, "error", "Account not found"));
        }
        return ResponseEntity.ok(Map.of("success", true,
                "userId", account.userId(), "role", account.role()));
    }

    /** GET /api/users/client/{id} */
    @GetMapping("/client/{id}")
    public ResponseEntity<?> getClientById(@PathVariable String id) {
        return clientService.findById(id)
                .<ResponseEntity<?>>map(profile -> ResponseEntity.ok(Map.of(
                        "success", true,
                        "user", profile
                )))
                .orElse(ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of(
                        "success", false,
                        "error", "Client not found"
                )));
    }

    /** PUT /api/users/client/{id} */
    @PutMapping("/client/{id}")
    public ResponseEntity<?> updateClientProfile(@PathVariable String id, @RequestBody com.askvocate.backend.dto.ProfileUpdateRequest dto) {
        try {
            if (dto.getEmail() != null) {
                dto.setEmail(com.askvocate.backend.service.EmailAccountService.normalize(dto.getEmail()));
                emailAccountService.requireEmailChangeAvailable(dto.getEmail(), id);
            }
            var profile = clientService.updateClientProfile(id, dto);
            return ResponseEntity.ok(Map.of("success", true, "message", "Profile updated successfully", "user", profile));
        } catch (IllegalArgumentException e) {
            HttpStatus status = e.getMessage() != null && e.getMessage().contains("already exists")
                    ? HttpStatus.CONFLICT : HttpStatus.NOT_FOUND;
            return ResponseEntity.status(status).body(Map.of("success", false, "error", e.getMessage()));
        }
    }

    /** GET /api/users/lawyer/fresher/{id} */
    @GetMapping("/lawyer/fresher/{id}")
    public ResponseEntity<?> getLawyerFresherById(@PathVariable String id) {
        return lawyerFresherService.findById(id)
                .<ResponseEntity<?>>map(profile -> ResponseEntity.ok(Map.of(
                        "success", true,
                        "user", profile
                )))
                .orElse(ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of(
                        "success", false,
                        "error", "Fresher lawyer not found"
                )));
    }

    /** PUT /api/users/lawyer/fresher/{id} */
    @PutMapping("/lawyer/fresher/{id}")
    public ResponseEntity<?> updateLawyerFresherProfile(@PathVariable String id, @RequestBody com.askvocate.backend.dto.ProfileUpdateRequest dto) {
        try {
            if (dto.getEmail() != null) {
                dto.setEmail(com.askvocate.backend.service.EmailAccountService.normalize(dto.getEmail()));
                emailAccountService.requireEmailChangeAvailable(dto.getEmail(), id);
            }
            var profile = lawyerFresherService.updateLawyerFresherProfile(id, dto);
            return ResponseEntity.ok(Map.of("success", true, "message", "Profile updated successfully", "user", profile));
        } catch (IllegalArgumentException e) {
            HttpStatus status = e.getMessage() != null && e.getMessage().contains("already exists")
                    ? HttpStatus.CONFLICT : HttpStatus.NOT_FOUND;
            return ResponseEntity.status(status).body(Map.of("success", false, "error", e.getMessage()));
        }
    }

    /** GET /api/users/lawyer/experienced/{id} */
    @GetMapping("/lawyer/experienced/{id}")
    public ResponseEntity<?> getLawyerExperiencedById(@PathVariable String id) {
        return lawyerExperiencedService.findById(id)
                .<ResponseEntity<?>>map(profile -> ResponseEntity.ok(Map.of(
                        "success", true,
                        "user", profile
                )))
                .orElse(ResponseEntity.status(HttpStatus.NOT_FOUND).body(Map.of(
                        "success", false,
                        "error", "Experienced lawyer not found"
                )));
    }
    /** PUT /api/users/lawyer/experienced/{id} */
    @PutMapping("/lawyer/experienced/{id}")
    public ResponseEntity<?> updateLawyerExperiencedProfile(@PathVariable String id, @RequestBody com.askvocate.backend.dto.ProfileUpdateRequest dto) {
        try {
            if (dto.getEmail() != null) {
                dto.setEmail(com.askvocate.backend.service.EmailAccountService.normalize(dto.getEmail()));
                emailAccountService.requireEmailChangeAvailable(dto.getEmail(), id);
            }
            var profile = lawyerExperiencedService.updateLawyerExperiencedProfile(id, dto);
            return ResponseEntity.ok(Map.of("success", true, "message", "Profile updated successfully", "user", profile));
        } catch (IllegalArgumentException e) {
            HttpStatus status = e.getMessage() != null && e.getMessage().contains("already exists")
                    ? HttpStatus.CONFLICT : HttpStatus.NOT_FOUND;
            return ResponseEntity.status(status).body(Map.of("success", false, "error", e.getMessage()));
        }
    }
}
