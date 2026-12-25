/// Immutable form payload used when registering or updating a patient offline.
class PatientFormData {
  const PatientFormData({
    required this.fullName,
    this.dateOfBirth,
    this.sex,
    this.mobileNumber,
    this.altPhone,
    this.email,
    this.address,
    this.emergencyContact,
    this.heightCm,
    this.weightKg,
    this.dominantHand,
    this.occupation,
    this.medicalHistory,
    this.surgicalHistory,
    this.existingDevices,
    this.allergies,
    this.registrationDate,
    this.referringClinician,
    this.referralHospital,
    this.assignedClinicianId,
    this.dataProcessingConsent = false,
    this.photographyConsent = false,
    this.aiProcessingConsent = false,
  });

  final String fullName;
  final DateTime? dateOfBirth;
  final String? sex;
  final String? mobileNumber;
  final String? altPhone;
  final String? email;
  final String? address;
  final String? emergencyContact;
  final double? heightCm;
  final double? weightKg;
  final String? dominantHand;
  final String? occupation;
  final String? medicalHistory;
  final String? surgicalHistory;
  final String? existingDevices;
  final String? allergies;
  final DateTime? registrationDate;
  final String? referringClinician;
  final String? referralHospital;
  final String? assignedClinicianId;
  final bool dataProcessingConsent;
  final bool photographyConsent;
  final bool aiProcessingConsent;
}
