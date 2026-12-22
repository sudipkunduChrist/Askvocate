package com.askvocate.backend.service;

import com.askvocate.backend.model.ClientProfile;
import com.askvocate.backend.model.LawyerFresherProfile;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AuthServiceGoogleTest {
    @Mock ClientService clientService;
    @Mock LawyerFresherService lawyerFresherService;
    @Mock LawyerExperiencedService lawyerExperiencedService;
    @Mock EmailAccountService emailAccountService;
    @InjectMocks AuthService authService;

    @BeforeEach
    void savedProfilesEchoBack() {
        lenient().when(clientService.saveGoogleClient(any())).thenAnswer(call -> call.getArgument(0));
        lenient().when(lawyerFresherService.saveGoogleLawyerFresher(any())).thenAnswer(call -> call.getArgument(0));
        lenient().when(lawyerExperiencedService.saveGoogleLawyerExperienced(any())).thenAnswer(call -> call.getArgument(0));
    }

    @Test
    void signInWithoutTargetRoleSignsInExistingAccount() {
        ClientProfile existing = ClientProfile.builder()
                .id("c1").name("Asha").email("asha@example.com").build();
        when(emailAccountService.findAccount("asha@example.com"))
                .thenReturn(Optional.of(new EmailAccountService.Account("CLIENT", existing)));

        Map<String, Object> result = authService.loginWithGoogleProfile(
                "Asha@Example.com", "Asha", "https://pic", null);

        assertEquals("CLIENT", result.get("role"));
        assertEquals(false, result.get("isNewUser"));
        assertEquals("https://pic", result.get("profileImageUrl"));
        verify(clientService, never()).saveGoogleClient(any());
    }

    @Test
    void signInWithoutTargetRoleNeverCreatesANewAccount() {
        when(emailAccountService.findAccount("new@example.com")).thenReturn(Optional.empty());

        IllegalArgumentException error = assertThrows(
                IllegalArgumentException.class,
                () -> authService.loginWithGoogleProfile("new@example.com", "New", null, null));

        assertTrue(error.getMessage().contains("sign up first"));
        verify(clientService, never()).saveGoogleClient(any());
        verify(lawyerFresherService, never()).saveGoogleLawyerFresher(any());
        verify(lawyerExperiencedService, never()).saveGoogleLawyerExperienced(any());
    }

    @Test
    void signUpWithTargetRoleCreatesLawyerAccount() {
        when(emailAccountService.findAccount("kabir@example.com")).thenReturn(Optional.empty());

        Map<String, Object> result = authService.loginWithGoogleProfile(
                "kabir@example.com", "Kabir", null, "LAWYER_FRESHER");

        assertEquals("LAWYER_FRESHER", result.get("role"));
        assertEquals(true, result.get("isNewUser"));
        assertTrue(result.get("user") instanceof LawyerFresherProfile);
        verify(lawyerFresherService).saveGoogleLawyerFresher(any());
    }

    @Test
    void signUpWithTargetRoleCreatesClientAccount() {
        when(emailAccountService.findAccount("client@example.com")).thenReturn(Optional.empty());

        Map<String, Object> result = authService.loginWithGoogleProfile(
                "client@example.com", "Client", null, "CLIENT");

        assertEquals("CLIENT", result.get("role"));
        assertEquals(true, result.get("isNewUser"));
        verify(clientService).saveGoogleClient(any());
    }
}
